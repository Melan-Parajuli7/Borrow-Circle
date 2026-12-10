import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/core/constants/app_constants.dart';
import 'package:borrowcircle/core/network/api_client.dart';
import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/models/conversation_model.dart';
import 'package:borrowcircle/data/models/group_model.dart';
import 'package:borrowcircle/data/models/item_model.dart';
import 'package:borrowcircle/data/models/loan_charges_model.dart';
import 'package:borrowcircle/data/models/loan_model.dart';
import 'package:borrowcircle/data/models/message_model.dart';
import 'package:borrowcircle/data/models/paged.dart';
import 'package:borrowcircle/data/models/request_model.dart';
import 'package:borrowcircle/data/models/review_model.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';
import 'package:borrowcircle/data/repositories/auth_repository_impl.dart';
import 'package:borrowcircle/data/repositories/group_repository.dart';
import 'package:borrowcircle/data/repositories/item_repository.dart';
import 'package:borrowcircle/data/repositories/loan_repository.dart';
import 'package:borrowcircle/data/repositories/request_repository.dart';
import 'package:borrowcircle/data/repositories/review_repository.dart';
import 'package:borrowcircle/data/repositories/review_repository_impl.dart';
import 'package:borrowcircle/data/services/chat_service.dart';
import 'package:borrowcircle/presentation/screens/chat_page.dart';
import 'package:borrowcircle/presentation/screens/choose_group_screen.dart';
import 'package:borrowcircle/presentation/screens/join_group_screen.dart';
import 'package:borrowcircle/presentation/screens/legal_screen.dart';
import 'package:borrowcircle/presentation/screens/loans_screen.dart';
import 'package:borrowcircle/presentation/screens/make_request_screen.dart';
import 'package:borrowcircle/presentation/screens/manage_group_screen.dart';
import 'package:borrowcircle/presentation/screens/requests_screen.dart';
import 'package:borrowcircle/presentation/screens/review_screen.dart';
import 'package:borrowcircle/presentation/screens/reviews_screen.dart';
import 'package:borrowcircle/presentation/screens/saved_items_screen.dart';
import 'package:borrowcircle/presentation/theme/app_theme.dart';
import 'package:borrowcircle/presentation/utils/format.dart';
import 'package:borrowcircle/presentation/utils/receipt_export_service.dart';
import 'package:borrowcircle/presentation/widgets/chat_input_field.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/conversation_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/favorites_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/group_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/item_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/loan_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/request_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/review_viewmodel.dart';

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this._user);
  final UserModel _user;

  @override
  UserModel? get currentUser => _user;
  @override
  Future<UserModel?> restoreSession() async => _user;
  @override
  bool get isLoggedIn => true;
  @override
  String? get accessToken => 'tok';
  @override
  String? get refreshToken => 'ref';
  @override
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async => throw UnimplementedError();
  @override
  Future<AuthResponse> register({
    required String fullName,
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

class _FakeReviewRepo implements ReviewRepository {
  @override
  Future<ReviewModel> createReview({
    required int loanId,
    required int rating,
    String? comment,
  }) async => throw UnimplementedError();

  @override
  Future<ReviewsResult> getReceived({int page = 1, int limit = 20}) async =>
      const ReviewsResult(
        summary: ReviewSummary(total: 1, average: 4.8),
        reviews: Paged(
          data: [
            ReviewModel(
              id: 1,
              loanId: 11,
              reviewerId: 2,
              revieweeId: 1,
              rating: 5,
              comment: 'Super smooth pickup!',
              reviewerName: 'Alice Student',
              itemTitle: 'TI-84 Calculator',
            ),
          ],
          total: 1,
          page: 1,
          limit: 20,
          hasMore: false,
        ),
      );

  @override
  Future<ReviewsResult> getGiven({int page = 1, int limit = 50}) async =>
      const ReviewsResult(
        summary: ReviewSummary(),
        reviews: Paged(
          data: [
            ReviewModel(
              id: 2,
              loanId: 12,
              reviewerId: 1,
              revieweeId: 3,
              rating: 4,
              comment: 'Returned clean and on time.',
              revieweeName: 'Noah Williams',
              itemTitle: 'Arduino Kit',
            ),
          ],
          total: 1,
          page: 1,
          limit: 50,
          hasMore: false,
        ),
      );

  @override
  Future<ReviewsResult> getUserReviews(
    int userId, {
    int page = 1,
    int limit = 5,
  }) async => getReceived();
}

class _FakeItemRepo implements ItemRepository {
  _FakeItemRepo(this._items);
  final List<ItemModel> _items;

  @override
  Future<Paged<ItemModel>> getItems({
    String? search,
    String? category,
    String? condition,
    bool? available,
    double? minPrice,
    double? maxPrice,
    String? pickupZone,
    bool? examEssential,
    bool? featured,
    String? availableFrom,
    String? availableTo,
    String? sort,
    int page = 1,
    int limit = 10,
  }) async => Paged(
    data: _items,
    total: _items.length,
    page: 1,
    limit: 10,
    hasMore: false,
  );

  @override
  Future<Paged<ItemModel>> getMyItems({int page = 1, int limit = 50}) async =>
      const Paged(data: [], total: 0, page: 1, limit: 50, hasMore: false);

  @override
  Future<ItemModel> getItem(int id) async =>
      _items.firstWhere((i) => i.id == id);

  @override
  Future<ItemModel> createItem({
    required String title,
    String? description,
    String? category,
    String condition = 'good',
    bool isGroupItem = false,
    String? groupName,
    String? imagePath,
    double itemValue = 0,
    double depositAmount = 0,
    double perDayCharge = 0,
    double insuranceAmount = 0,
    String insuranceType = 'per_loan',
    double minBorrowerRating = 0,
    String? pickupZone,
    bool isExamEssential = false,
  }) async => throw UnimplementedError();

  @override
  Future<ItemModel> updateItem(
    int id, {
    required String title,
    String? description,
    String? category,
    required String condition,
    required bool isGroupItem,
    String? groupName,
    bool? isAvailable,
    String? imagePath,
    double itemValue = 0,
    double depositAmount = 0,
    double perDayCharge = 0,
    double insuranceAmount = 0,
    String insuranceType = 'per_loan',
    double minBorrowerRating = 0,
    String? pickupZone,
    bool isExamEssential = false,
  }) async => throw UnimplementedError();

  @override
  Future<void> deleteItem(int id) async {}
}

class _FakeGroupRepo implements GroupRepository {
  _FakeGroupRepo(this._groups);
  final List<GroupModel> _groups;

  @override
  Future<List<GroupModel>> getGroups() async => _groups;

  @override
  Future<List<GroupModel>> findGroupAlternatives(String title) async =>
      _groups;
}

class _FakeRequestRepo implements RequestRepository {
  _FakeRequestRepo({this.incoming = const [], this.sent = const []});
  final List<RequestModel> incoming;
  final List<RequestModel> sent;
  int? lastCreatedItemId;
  int? lastApprovedId;

  @override
  Future<RequestModel> createRequest({
    required int itemId,
    required String startDate,
    required String endDate,
    String? message,
  }) async {
    lastCreatedItemId = itemId;
    return RequestModel(
      id: 99,
      itemId: itemId,
      requesterId: 1,
      ownerId: 2,
      startDate: startDate,
      endDate: endDate,
      status: 'pending',
      message: message,
    );
  }

  @override
  Future<Paged<RequestModel>> getMy({int page = 1, int limit = 50}) async =>
      Paged(
        data: sent,
        total: sent.length,
        page: 1,
        limit: 50,
        hasMore: false,
      );

  @override
  Future<Paged<RequestModel>> getIncoming({
    int page = 1,
    int limit = 50,
  }) async => Paged(
    data: incoming,
    total: incoming.length,
    page: 1,
    limit: 50,
    hasMore: false,
  );

  @override
  Future<RequestModel> getRequest(int id) async =>
      incoming.firstWhere((r) => r.id == id);

  @override
  Future<RequestModel> approve(int id) async {
    lastApprovedId = id;
    final found = incoming.firstWhere((r) => r.id == id);
    return RequestModel(
      id: found.id,
      itemId: found.itemId,
      requesterId: found.requesterId,
      ownerId: found.ownerId,
      startDate: found.startDate,
      endDate: found.endDate,
      status: 'approved',
      message: found.message,
      loanId: found.loanId,
      itemTitle: found.itemTitle,
      itemImage: found.itemImage,
      requesterName: found.requesterName,
      requesterAvatar: found.requesterAvatar,
      ownerName: found.ownerName,
      createdAt: found.createdAt,
    );
  }

  @override
  Future<RequestModel> reject(int id) async =>
      incoming.firstWhere((r) => r.id == id);

  @override
  Future<RequestModel> cancel(int id) async =>
      incoming.firstWhere((r) => r.id == id);
}

class _FakeLoanRepo implements LoanRepository {
  @override
  Future<LoanModel> createLoan(int requestId) async =>
      throw UnimplementedError();
  @override
  Future<Paged<LoanModel>> getBorrowing({int page = 1, int limit = 50}) async =>
      const Paged(data: [], total: 0, page: 1, limit: 50, hasMore: false);
  @override
  Future<Paged<LoanModel>> getLending({int page = 1, int limit = 50}) async =>
      const Paged(data: [], total: 0, page: 1, limit: 50, hasMore: false);
  @override
  Future<LoanModel> getLoan(int id) async => throw UnimplementedError();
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
      const LoanCharges(requestId: 6, itemValue: 500, depositAmount: 100);
  @override
  Future<LoanModel> payDeposit(int loanId, String method, {String? reference}) async =>
      throw UnimplementedError();
  @override
  Future<LoanModel> payInsurance(
    int loanId,
    String method, {
    String? reference,
  }) async => throw UnimplementedError();
  @override
  Future<LoanModel> payRental(int loanId, String method, {String? reference}) async =>
      throw UnimplementedError();
  @override
  Future<LoanModel> refundDeposit(int loanId, {String? reference}) async =>
      throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ReviewRepositoryImpl parses both Worker flat and Express wrapped JSON', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final workerClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'success': true,
          'summary': {'total': 2, 'average': 4.5},
          'reviews': [
            {
              'id': 1,
              'loan_id': 10,
              'reviewer_id': 2,
              'reviewee_id': 1,
              'rating': 5,
              'comment': 'Great!',
              'reviewer_name': 'Alice',
              'reviewee_name': 'Me',
              'item_title': 'Kit',
            },
          ],
          'page': 1,
          'limit': 20,
          'total': 1,
          'has_more': false,
        }),
        200,
      );
    });
    final repoWorker = ReviewRepositoryImpl(ApiClient(workerClient, prefs));
    final workerRes = await repoWorker.getReceived();
    expect(workerRes.summary.total, 2);
    expect(workerRes.summary.average, 4.5);
    expect(workerRes.reviews.data.length, 1);

    final expressClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'success': true,
          'result': {
            'summary': {'total': 1, 'average': 4.0},
            'reviews': [
              {
                'id': 2,
                'loan_id': 11,
                'reviewer_id': 3,
                'reviewee_id': 1,
                'rating': 4,
                'reviewer_name': 'Bob',
                'reviewee_name': 'Me',
                'item_title': 'Meter',
              },
            ],
            'page': 1,
            'limit': 20,
            'total': 1,
            'has_more': false,
          },
        }),
        200,
      );
    });
    final repoExpress = ReviewRepositoryImpl(ApiClient(expressClient, prefs));
    final expressRes = await repoExpress.getReceived();
    expect(expressRes.summary.total, 1);
    expect(expressRes.reviews.data.first.reviewerName, 'Bob');
  });

  testWidgets('ReviewsScreen renders Received and Given tabs', (tester) async {
    final vm = ReviewViewModel(_FakeReviewRepo());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(theme: AppTheme.light, home: const ReviewsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4.8 out of 5.0'), findsOneWidget);
    expect(find.text('Super smooth pickup!'), findsOneWidget);

    await tester.tap(find.text('Given (1)'));
    await tester.pumpAndSettle();
    expect(find.text('For Noah Williams'), findsOneWidget);
    expect(find.text('Returned clean and on time.'), findsOneWidget);
  });

  testWidgets('FavoritesViewModel and SavedItemsScreen manage per-user bookmarks', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const item = ItemModel(
      id: 7,
      title: 'Oscilloscope',
      ownerId: 2,
      ownerName: 'Maya',
    );
    final favVm = FavoritesViewModel();
    await favVm.load(1);
    expect(await favVm.toggle(7), isTrue);

    final itemVm = ItemViewModel(_FakeItemRepo([item]));
    await itemVm.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: favVm),
          ChangeNotifierProvider.value(value: itemVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SavedItemsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Oscilloscope'), findsOneWidget);

    favVm.reset();
    await tester.pumpAndSettle();
    expect(find.text('No saved items yet'), findsOneWidget);
  });

  testWidgets('ChooseGroupScreen sends group request for selected group item', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const me = UserModel(id: 1, fullName: 'Melan', email: 'm@beds.ac.uk');
    const peerItem = ItemModel(
      id: 10,
      title: 'Arduino Uno kit',
      ownerId: 2,
      ownerName: 'Alex Rivera',
    );
    const groupItem = ItemModel(
      id: 20,
      title: 'Arduino Uno kit',
      ownerId: 3,
      ownerName: 'Utsav Acharya',
      isGroupItem: true,
      groupName: 'IoT Group',
    );
    const group = GroupModel(name: 'IoT Group', items: [groupItem]);

    final authVm = AuthViewModel(_FakeAuthRepo(me));
    await authVm.tryAutoLogin();
    final groupVm = GroupViewModel(_FakeGroupRepo([group]));
    await groupVm.load();
    final reqRepo = _FakeRequestRepo();
    final reqVm = RequestViewModel(reqRepo);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider.value(value: groupVm),
          ChangeNotifierProvider.value(value: reqVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChooseGroupScreen(
            item: peerItem,
            startDate: '2026-12-10',
            endDate: '2026-12-12',
            groups: [group],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SELECT GROUP / 2 OF 2'), findsOneWidget);
    expect(find.text('IoT Group'), findsOneWidget);

    await tester.tap(find.text('Send Group Request'));
    await tester.pumpAndSettle();
    expect(reqRepo.lastCreatedItemId, 20);
  });

  testWidgets('MakeRequestScreen shows Peer-to-Peer vs Peer-to-Group toggle', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const me = UserModel(id: 1, fullName: 'Melan', email: 'm@beds.ac.uk');
    const peerItem = ItemModel(
      id: 10,
      title: 'Arduino Uno kit',
      ownerId: 2,
      ownerName: 'Alex Rivera',
    );
    const groupItem = ItemModel(
      id: 20,
      title: 'Arduino Uno kit',
      ownerId: 3,
      ownerName: 'Utsav',
      isGroupItem: true,
      groupName: 'IoT Group',
    );
    final authVm = AuthViewModel(_FakeAuthRepo(me));
    await authVm.tryAutoLogin();
    final groupVm = GroupViewModel(
      _FakeGroupRepo([const GroupModel(name: 'IoT Group', items: [groupItem])]),
    );
    await groupVm.load();
    final reqVm = RequestViewModel(_FakeRequestRepo());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider.value(value: groupVm),
          ChangeNotifierProvider.value(value: reqVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const MakeRequestScreen(
            item: peerItem,
            groupAlternatives: [groupItem],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Send Request'), findsOneWidget);

    await tester.tap(find.text('Peer-to-Group'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a group'), findsOneWidget);
  });

  testWidgets('JoinGroupScreen joins group and ManageGroupScreen approves request', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const me = UserModel(id: 1, fullName: 'Melan', email: 'm@beds.ac.uk');
    const myGroupItem = ItemModel(
      id: 30,
      title: 'Sensor Kit',
      ownerId: 1,
      ownerName: 'Melan',
      isGroupItem: true,
      groupName: 'IoT Group',
    );
    const otherGroupItem = ItemModel(
      id: 31,
      title: 'Motor Driver',
      ownerId: 4,
      ownerName: 'Priya',
      isGroupItem: true,
      groupName: 'Robotics Club',
    );
    const req = RequestModel(
      id: 55,
      itemId: 30,
      requesterId: 9,
      ownerId: 1,
      startDate: '2026-12-10',
      endDate: '2026-12-12',
      status: 'pending',
      itemTitle: 'Sensor Kit',
      requesterName: 'Ethan',
    );

    final authVm = AuthViewModel(_FakeAuthRepo(me));
    await authVm.tryAutoLogin();
    final groupVm = GroupViewModel(
      _FakeGroupRepo([
        const GroupModel(name: 'IoT Group', items: [myGroupItem]),
        const GroupModel(name: 'Robotics Club', items: [otherGroupItem]),
      ]),
    );
    await groupVm.load();
    await groupVm.loadJoined(me.id);
    final reqRepo = _FakeRequestRepo(incoming: [req]);
    final reqVm = RequestViewModel(reqRepo);
    await reqVm.load();
    final loanVm = LoanViewModel(_FakeLoanRepo());
    final itemVm = ItemViewModel(_FakeItemRepo([myGroupItem, otherGroupItem]));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider.value(value: groupVm),
          ChangeNotifierProvider.value(value: reqVm),
          ChangeNotifierProvider.value(value: loanVm),
          ChangeNotifierProvider.value(value: itemVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const JoinGroupScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Robotics Club'), findsOneWidget);
    await tester.tap(find.text('Join group'));
    await tester.pumpAndSettle();
    expect(groupVm.isJoined('Robotics Club'), isTrue);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider.value(value: groupVm),
          ChangeNotifierProvider.value(value: reqVm),
          ChangeNotifierProvider.value(value: loanVm),
          ChangeNotifierProvider.value(value: itemVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ManageGroupScreen(
            group: GroupModel(name: 'IoT Group', items: [myGroupItem]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Group Coordinator View'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(reqRepo.lastApprovedId, 55);
  });

  testWidgets('LegalDocumentScreen renders Terms of Service and Privacy Policy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: LegalDocumentScreen.terms()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Terms of Service'), findsOneWidget);
    expect(find.text('1. Campus Eligibility'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LegalDocumentScreen.privacy(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('1. Information We Collect'), findsOneWidget);
  });

  test('AuthViewModel.tryBiometricLogin restores session after logout when fingerprint is enabled', () async {
    SharedPreferences.setMockInitialValues({
      AppConstants.fingerprintEnabledKey: true,
      AppConstants.tokenKey: 'demo-access-token',
      AppConstants.refreshTokenKey: 'demo-refresh-token',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = AuthRepositoryImpl(
      ApiClient(MockClient((_) async => http.Response('{}', 200)), prefs),
      prefs,
    );
    final authVm = AuthViewModel(repo);

    // Logout keeps biometricRefreshTokenKey while clearing active session tokens.
    await authVm.logout();
    expect(prefs.getString(AppConstants.refreshTokenKey), isNull);
    expect(
      prefs.getString(AppConstants.biometricRefreshTokenKey),
      'demo-refresh-token',
    );

    // tryAutoLogin stays logged out until biometric unlock runs.
    await authVm.tryAutoLogin();
    expect(authVm.isLoggedIn, isFalse);

    final ok = await authVm.tryBiometricLogin();
    expect(ok, isTrue);
    expect(authVm.isLoggedIn, isTrue);
  });

  test('ReceiptExportService generates valid PDF 1.4 bytes and writes return PDF file', () async {
    final loan = LoanModel(
      id: 42,
      requestId: 10,
      itemId: 5,
      borrowerId: 1,
      ownerId: 2,
      startDate: '2026-12-01',
      endDate: '2026-12-04',
      status: 'returned',
      stage: 'returned',
      handedOverAt: DateTime.utc(2026, 12, 1, 10),
      returnedAt: DateTime.utc(2026, 12, 4, 15),
      itemTitle: 'Arduino Uno Kit',
      borrowerName: 'Melan Parajuli',
      ownerName: 'Krishna Aryal',
      depositAmount: 500,
      depositPaid: true,
      depositRefunded: true,
      refundReference: 'BCREF-RET-42',
    );

    final bytes = ReceiptExportService.buildReturnPdfBytes(loan);
    final raw = latin1.decode(bytes);
    expect(raw.startsWith('%PDF-1.4\n'), isTrue);
    expect(raw.trimRight().endsWith('%%EOF'), isTrue);
    expect(raw.contains('xref'), isTrue);
    expect(raw.contains('Arduino Uno Kit'), isTrue);
    expect(raw.contains('BC1042'), isTrue);
    expect(raw.contains('BCREF-RET-42'), isTrue);

    final multiLoans = List.generate(
      14,
      (idx) => LoanModel(
        id: idx + 1,
        requestId: idx + 1,
        itemId: idx + 1,
        borrowerId: 1,
        ownerId: 2,
        startDate: '2026-11-01',
        endDate: '2026-11-05',
        status: 'returned',
        stage: 'returned',
        itemTitle: 'Lab Equipment #${idx + 1}',
        borrowerName: 'Melan',
        ownerName: 'Owner',
      ),
    );
    final historyBytes = ReceiptExportService.buildHistoryPdfBytes(
      multiLoans,
      filterLabel: 'All (2026)',
      myId: 1,
    );
    final historyRaw = latin1.decode(historyBytes);
    expect(historyRaw.startsWith('%PDF-1.4\n'), isTrue);
    expect(historyRaw.contains('/Count 2'), isTrue);

    final tmp = await Directory.systemTemp.createTemp('bc_pdf_test_');
    try {
      final result = await ReceiptExportService.downloadReturnPdf(
        loan,
        targetDir: tmp,
      );
      final savedFile = File(result.uriOrPath);
      expect(savedFile.existsSync(), isTrue);
      expect(savedFile.lengthSync(), bytes.length);
    } finally {
      await tmp.delete(recursive: true);
    }
  });

  testWidgets('ReviewScreen and returned LoanCard expose Download return PDF', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const me = UserModel(id: 1, fullName: 'Melan', email: 'm@beds.ac.uk');
    const returnedLoan = LoanModel(
      id: 42,
      requestId: 10,
      itemId: 5,
      borrowerId: 1,
      ownerId: 2,
      startDate: '2026-12-01',
      endDate: '2026-12-04',
      status: 'returned',
      stage: 'returned',
      itemTitle: 'Arduino Uno Kit',
      borrowerName: 'Melan',
      ownerName: 'Krishna',
    );
    final authVm = AuthViewModel(_FakeAuthRepo(me));
    await authVm.tryAutoLogin();
    final reviewVm = ReviewViewModel(_FakeReviewRepo());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider.value(value: reviewVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ReviewScreen(loan: returnedLoan),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Download return PDF'), findsOneWidget);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider.value(value: reviewVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: LoanCard(loan: returnedLoan, myId: 1),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Download PDF'), findsOneWidget);
    expect(find.text('Receipt'), findsOneWidget);
  });

  test('Fmt.parseDateTime, MessageModel, and ConversationModel treat SQLite naive timestamps as UTC', () {
    const sqliteUtc = '2026-12-05 03:00:00';
    final expectedUtc = DateTime.utc(2026, 12, 5, 3, 0, 0);

    final parsed = Fmt.parseDateTime(sqliteUtc);
    expect(parsed, expectedUtc);
    expect(parsed?.isUtc, isTrue);

    final msg = MessageModel.fromJson({
      'id': 1,
      'conversation_id': 2,
      'sender_id': 3,
      'text': 'Hello',
      'created_at': sqliteUtc,
      'is_read': 0,
    });
    expect(msg.sentAt, expectedUtc);
    expect(msg.sentAt.isUtc, isTrue);

    final conv = ConversationModel.fromJson({
      'id': 2,
      'participant_id': 1,
      'participant_name': 'Admin',
      'participant_role': 'admin',
      'type': 'admin',
      'can_send': true,
      'last_message_at': sqliteUtc,
    });
    expect(conv.lastMessageAt, expectedUtc);
    expect(conv.lastMessageAt?.isUtc, isTrue);
    expect(conv.isAdminChat, isTrue);
  });

  testWidgets('ChatPage locks input for closed user chat but keeps Admin chat open', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final mockChatService = ChatService(
      ApiClient(
        MockClient((_) async => http.Response(jsonEncode({'messages': []}), 200)),
        prefs,
      ),
    );
    const me = UserModel(id: 2, fullName: 'Nabin', email: 'n@beds.ac.uk');
    final authVm = AuthViewModel(_FakeAuthRepo(me));
    await authVm.tryAutoLogin();

    const closedUserConv = ConversationModel(
      id: 10,
      participantId: 3,
      participantName: 'Melan',
      participantRole: 'user',
      itemId: 5,
      type: 'item',
      canSend: false,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          Provider<ChatService>.value(value: mockChatService),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatPage(conversation: closedUserConv),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChatInputField), findsNothing);
    expect(
      find.text(
        'Chat is only available during an active borrow request or loan.',
      ),
      findsOneWidget,
    );

    const adminConv = ConversationModel(
      id: 11,
      participantId: 1,
      participantName: 'Admin',
      participantRole: 'admin',
      type: 'admin',
      canSend: true,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          Provider<ChatService>.value(value: mockChatService),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatPage(conversation: adminConv),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChatInputField), findsOneWidget);
  });

  testWidgets('RequestsScreen auto-opens Received for pending incoming requests and updates on Approve', (
    tester,
  ) async {
    const sentReq = RequestModel(
      id: 5,
      itemId: 6,
      requesterId: 2,
      ownerId: 1,
      startDate: '2026-12-06',
      endDate: '2026-12-07',
      status: 'approved',
      itemTitle: 'test',
      ownerName: 'Admin',
    );
    const pendingIncoming = RequestModel(
      id: 6,
      itemId: 7,
      requesterId: 3,
      ownerId: 2,
      startDate: '2026-12-06',
      endDate: '2026-12-10',
      status: 'pending',
      itemTitle: 'Lions Int',
      requesterName: 'Melan Parajuli',
      ownerName: 'Nabin Dhakal',
    );
    const startedIncoming = RequestModel(
      id: 1,
      itemId: 1,
      requesterId: 3,
      ownerId: 2,
      startDate: '2026-12-05',
      endDate: '2026-12-10',
      status: 'approved',
      loanId: 1,
      itemTitle: 'Scientific Calculator',
      requesterName: 'Melan Parajuli',
      ownerName: 'Nabin Dhakal',
    );

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final mockChatService = ChatService(
      ApiClient(
        MockClient((_) async => http.Response(jsonEncode({'messages': []}), 200)),
        prefs,
      ),
    );
    final reqRepo = _FakeRequestRepo(
      sent: [sentReq],
      incoming: [pendingIncoming, startedIncoming],
    );
    final reqVm = RequestViewModel(reqRepo);
    await reqVm.load();
    final loanVm = LoanViewModel(_FakeLoanRepo());
    final convVm = ConversationViewModel(mockChatService);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: reqVm),
          ChangeNotifierProvider.value(value: loanVm),
          ChangeNotifierProvider.value(value: convVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: RequestsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lions Int'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Open handover'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(reqRepo.lastApprovedId, 6);
    if (find.text('Got it').evaluate().isNotEmpty) {
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Start handover'), findsOneWidget);
  });
}
