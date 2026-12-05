// Tests for the handover & chat UX work:
//  - the handover screen keeps its header pinned, styles the refresh button
//    and polls the loan while the borrower waits for the owner
//  - the chat input sends on the physical Enter key (and not on Shift+Enter)
//  - sent messages carry a single tick, read ones a blue double tick
//
// Run with:  flutter test

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/models/loan_charges_model.dart';
import 'package:borrowcircle/data/models/loan_model.dart';
import 'package:borrowcircle/data/models/message_model.dart';
import 'package:borrowcircle/data/models/paged.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';
import 'package:borrowcircle/data/repositories/loan_repository.dart';
import 'package:borrowcircle/presentation/screens/handover_screen.dart';
import 'package:borrowcircle/presentation/screens/return_item_screen.dart';
import 'package:borrowcircle/presentation/theme/app_theme.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/loan_viewmodel.dart';
import 'package:borrowcircle/presentation/widgets/chat_input_field.dart';
import 'package:borrowcircle/presentation/widgets/message_bubble.dart';

// ---------------------------------------------------------------- fakes

/// Auth repository stub with a fixed logged-in user.
class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._user);

  final UserModel _user;

  @override
  UserModel? get currentUser => _user;

  @override
  Future<UserModel?> restoreSession() async => _user;

  @override
  bool get isLoggedIn => true;

  @override
  String? get accessToken => 'test-token';

  @override
  String? get refreshToken => 'test-refresh';

  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<UserModel> getMe() async => _user;

  @override
  Future<void> logout() async {}

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? avatarPath,
  }) async => _user;
}

/// Loan repository stub that counts fetches so the tests can see when the
/// screen re-reads the loan (manual refresh or the borrower's polling).
class _FakeLoanRepository implements LoanRepository {
  _FakeLoanRepository(this._loan);

  LoanModel _loan;
  int fetches = 0;

  /// How long a fetch takes, so tests can watch the in-flight state.
  Duration latency = Duration.zero;

  /// Swaps the loan the next fetch returns.
  void respondWith(LoanModel loan) => _loan = loan;

  @override
  Future<LoanModel> getLoan(int id) async {
    fetches++;
    if (latency > Duration.zero) await Future.delayed(latency);
    return _loan;
  }

  @override
  Future<LoanModel> createLoan(int requestId) async =>
      throw UnimplementedError();

  @override
  Future<Paged<LoanModel>> getBorrowing({int page = 1, int limit = 50}) async =>
      throw UnimplementedError();

  @override
  Future<Paged<LoanModel>> getLending({int page = 1, int limit = 50}) async =>
      throw UnimplementedError();

  @override
  Future<LoanModel> handover(int id, String code) async =>
      throw UnimplementedError();

  @override
  Future<LoanModel> returnLoan(int id) async => throw UnimplementedError();

  @override
  Future<LoanCharges> getCharges(int loanId) async =>
      throw UnimplementedError();

  @override
  Future<LoanCharges> quoteRequest(int requestId) async =>
      throw UnimplementedError();

  @override
  Future<LoanModel> payDeposit(
    int loanId,
    String method, {
    String? reference,
  }) => throw UnimplementedError();

  @override
  Future<LoanModel> payInsurance(
    int loanId,
    String method, {
    String? reference,
  }) => throw UnimplementedError();

  @override
  Future<LoanModel> payRental(int loanId, String method, {String? reference}) =>
      throw UnimplementedError();

  @override
  Future<LoanModel> refundDeposit(int loanId, {String? reference}) =>
      throw UnimplementedError();
}

/// A loan waiting to be handed over (or already handed over).
LoanModel _loan({
  String stage = 'awaiting_handover',
  int borrowerId = 4,
  int ownerId = 7,
  String? handoverCode = '123456',
  double perDayCharge = 0,
  int rentalDays = 0,
  double rentalTotal = 0,
  bool rentalPaid = false,
}) => LoanModel(
  id: 9,
  requestId: 3,
  itemId: 5,
  borrowerId: borrowerId,
  ownerId: ownerId,
  startDate: '2026-12-01',
  endDate: '2026-12-08',
  status: 'active',
  stage: stage,
  itemTitle: 'Canon R50',
  itemImage: null,
  borrowerName: 'Sam Doe',
  ownerName: 'Rin Oli',
  handoverCode: handoverCode,
  itemValue: 1000,
  depositAmount: 200,
  depositPaid: true,
  insuranceAmount: 100,
  insurancePaid: true,
  perDayCharge: perDayCharge,
  rentalDays: rentalDays,
  rentalTotal: rentalTotal,
  rentalPaid: rentalPaid,
);

/// Boots the handover screen for [user] with the fake repository in place.
Future<_FakeLoanRepository> _pumpHandover(
  WidgetTester tester,
  UserModel user,
  LoanModel loan,
) async {
  final repo = _FakeLoanRepository(loan);
  final auth = AuthViewModel(_FakeAuthRepository(user));
  await auth.tryAutoLogin();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => LoanViewModel(repo)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const HandoverScreen(loanId: 9),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Boots the return screen for [user] with the fake repository in place.
Future<void> _pumpReturn(
  WidgetTester tester,
  UserModel user,
  LoanModel loan,
) async {
  final repo = _FakeLoanRepository(loan);
  final auth = AuthViewModel(_FakeAuthRepository(user));
  await auth.tryAutoLogin();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => LoanViewModel(repo)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ReturnItemScreen(loan: loan),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

MessageModel _message({required bool isRead, required int senderId}) =>
    MessageModel(
      id: 1,
      conversationId: 12,
      senderId: senderId,
      text: 'See you at 3',
      sentAt: DateTime(2026, 11, 27, 15, 5),
      isRead: isRead,
    );

void main() {
  final borrower = const UserModel(
    id: 4,
    fullName: 'Sam Doe',
    email: 'sam@campus.edu',
  );
  final owner = const UserModel(
    id: 7,
    fullName: 'Rin Oli',
    email: 'rin@campus.edu',
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferences.getInstance();
  });

  // ------------------------------------------------------- handover screen

  group('HandoverScreen', () {
    testWidgets('keeps the title on top while the content scrolls', (
      tester,
    ) async {
      await _pumpHandover(tester, borrower, _loan());

      final title = find.descendant(
        of: find.byType(SliverAppBar),
        matching: find.text('Confirm handover'),
      );
      expect(title, findsOneWidget);
      final topBefore = tester.getTopLeft(title).dy;

      // Scroll the page down a long way; the pinned app bar must stay.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(title, findsOneWidget);
      // ...and it must still sit at the very top of the screen, unmoved.
      expect(tester.getTopLeft(title).dy, topBefore);
    });

    testWidgets(
      'owner gets a filled refresh button that re-reads the loan',
      (tester) async {
        final repo = await _pumpHandover(tester, owner, _loan());

        final button = find.widgetWithText(FilledButton, 'Refresh status');
        expect(button, findsOneWidget);
        expect(
          find.widgetWithIcon(FilledButton, Icons.refresh),
          findsOneWidget,
        );
        // primary background, white text.
        final style = tester.widget<FilledButton>(button).style;
        expect(
          style?.backgroundColor?.resolve(const <WidgetState>{}),
          AppTheme.light.colorScheme.primary,
        );
        expect(
          style?.foregroundColor?.resolve(const <WidgetState>{}),
          AppTheme.light.colorScheme.onPrimary,
        );

        // Hold the fetch open so the in-flight state is observable.
        repo.latency = const Duration(milliseconds: 100);
        await tester.tap(button);
        await tester.pump();

        // Spinner while the refresh is in flight, and the button is disabled.
        expect(find.byType(CircularProgressIndicator), findsWidgets);
        expect(tester.widget<FilledButton>(button).onPressed, isNull);

        await tester.pumpAndSettle();
        expect(repo.fetches, 2); // first load + the refresh
      },
    );

    testWidgets('borrower gets the confirm button and the header refresh action', (
      tester,
    ) async {
      final repo = await _pumpHandover(tester, borrower, _loan());

      final title = find.descendant(
        of: find.byType(SliverAppBar),
        matching: find.text('Confirm handover'),
      );
      expect(title, findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Confirm handover'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Refresh status'), findsNothing);

      // The refresh action lives in the header for the borrower.
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(repo.fetches, 2);
    });

    testWidgets('owner screen polls while the handover is pending', (
      tester,
    ) async {
      final repo = await _pumpHandover(tester, owner, _loan());
      expect(repo.fetches, 1);

      // The one-time code starts as 123456, so these digits are not on screen.
      expect(find.text('9'), findsNothing);
      expect(find.text('0'), findsNothing);

      // The 4-second poll re-reads the loan on its own.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(repo.fetches, greaterThan(1));

      // Whatever the next fetch returns repaints the code panel (each digit is
      // its own box, and the QR follows the same value).
      repo.respondWith(_loan(handoverCode: '908172'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(repo.fetches, greaterThan(2));
      expect(find.text('9'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
    });

    testWidgets('borrower screen does not poll', (tester) async {
      final repo = await _pumpHandover(tester, borrower, _loan());
      expect(repo.fetches, 1);

      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();
      expect(repo.fetches, 1);
    });

    testWidgets(
      'started loan hides the refresh action and shows the done row',
      (tester) async {
        await _pumpHandover(
          tester,
          borrower,
          _loan(stage: 'on_loan', handoverCode: null),
        );

        expect(find.text('Handover done'), findsOneWidget);
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.text('Message'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
      },
    );

    testWidgets(
      'borrower enters 6-digit code via keypad and enables Confirm handover',
      (tester) async {
        await _pumpHandover(tester, borrower, _loan());

        expect(find.text('HANDOVER CODE'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, 'Scan QR code'), findsOneWidget);

        final confirmBtn = find.widgetWithText(ElevatedButton, 'Confirm handover');
        expect(tester.widget<ElevatedButton>(confirmBtn).onPressed, isNull);

        // Scroll down so the 3x4 keypad is fully in the 800x600 test viewport.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -550));
        await tester.pumpAndSettle();

        for (final digit in ['1', '2', '3', '4', '5', '6']) {
          final keyFinder = find.text(digit).last;
          await tester.tap(keyFinder);
          await tester.pump();
        }

        // Scroll back up so the checkbox is below the pinned app bar.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 350));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(Checkbox));
        await tester.pump();

        expect(tester.widget<ElevatedButton>(confirmBtn).onPressed, isNotNull);
      },
    );

    testWidgets(
      'owner sees QR refresh fallback when handover code is missing and recovers on refresh',
      (tester) async {
        final repo = await _pumpHandover(
          tester,
          owner,
          _loan(handoverCode: null),
        );

        expect(find.text('Handover QR is not ready yet'), findsOneWidget);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text('Scan QR code'), findsNothing);

        repo.respondWith(_loan(handoverCode: '654321'));
        await tester.ensureVisible(find.text('Refresh QR & code'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Refresh QR & code'));
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text('Handover QR is not ready yet'), findsNothing);
      },
    );
  });

  // ------------------------------------------------- return screen charges

  group('ReturnItemScreen charges', () {
    testWidgets('the owner sees the per-day rent after handover', (
      tester,
    ) async {
      await _pumpReturn(
        tester,
        owner,
        _loan(
          stage: 'on_loan',
          perDayCharge: 50,
          rentalDays: 7,
          rentalTotal: 350,
          rentalPaid: true,
        ),
      );

      expect(find.text('Deposit, rent & insurance'), findsOneWidget);
      expect(find.text('Rent'), findsOneWidget);
      expect(find.textContaining('Rs 50.00/day'), findsOneWidget);
      expect(find.textContaining('7 days'), findsOneWidget);
      // Total = deposit 200 + rent 350 + insurance 100.
      expect(find.text('Rs 650.00'), findsOneWidget);
    });
  });

  // ------------------------------------------------------------- chat: Enter

  group('ChatInputField', () {
    testWidgets('physical Enter sends the message', (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatInputField(
              onSend: (text) async {
                sent.add(text);
                return true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'On my way');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(sent, ['On my way']);
      // The field is cleared once the send succeeded.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
    });

    testWidgets('Shift+Enter starts a new line instead of sending', (
      tester,
    ) async {
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatInputField(
              onSend: (text) async {
                sent.add(text);
                return true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'On my way');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();

      // Nothing was sent; the draft stays in the field ready for a newline.
      expect(sent, isEmpty);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'On my way',
      );
    });

    testWidgets('Enter does not send an empty field', (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatInputField(
              onSend: (text) async {
                sent.add(text);
                return true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(sent, isEmpty);
    });

    testWidgets('the send button still works', (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatInputField(
              onSend: (text) async {
                sent.add(text);
                return true;
              },
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'Bring the case');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(sent, ['Bring the case']);
    });
  });

  // ------------------------------------------------------- chat: read ticks

  group('MessageBubble read receipts', () {
    testWidgets('sent message shows a single muted tick until read', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: MessageBubble(
              message: _message(isRead: false, senderId: 4),
              isMine: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.done), findsOneWidget);
      expect(find.byIcon(Icons.done_all), findsNothing);
    });

    testWidgets('read message shows the blue double tick', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: MessageBubble(
              message: _message(isRead: true, senderId: 4),
              isMine: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.done_all), findsOneWidget);
      expect(find.byIcon(Icons.done), findsNothing);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.done_all)).color,
        Colors.blue.shade200,
      );
    });

    testWidgets('read tick stays legible on the dark sent bubble', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: MessageBubble(
              message: _message(isRead: true, senderId: 4),
              isMine: true,
            ),
          ),
        ),
      );

      expect(
        tester.widget<Icon>(find.byIcon(Icons.done_all)).color,
        Colors.blue.shade700,
      );
    });

    testWidgets('received messages carry no ticks', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: MessageBubble(
              message: _message(isRead: true, senderId: 7),
              isMine: false,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.done), findsNothing);
      expect(find.byIcon(Icons.done_all), findsNothing);
    });
  });
}
