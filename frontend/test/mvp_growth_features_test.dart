import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/core/network/api_client.dart';
import 'package:borrowcircle/data/models/community_models.dart';
import 'package:borrowcircle/data/models/item_model.dart';
import 'package:borrowcircle/data/models/loan_model.dart';
import 'package:borrowcircle/data/models/paged.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/item_repository.dart';
import 'package:borrowcircle/data/services/community_service.dart';
import 'package:borrowcircle/data/services/offline_cache_service.dart';
import 'package:borrowcircle/presentation/screens/auth_screen.dart';
import 'package:borrowcircle/presentation/screens/splash_screen.dart';
import 'package:borrowcircle/presentation/screens/wanted_board_screen.dart';
import 'package:borrowcircle/presentation/utils/notification_generator.dart';
import 'package:borrowcircle/presentation/utils/receipt_export_service.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/community_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/fingerprint_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/item_viewmodel.dart';
import 'package:borrowcircle/data/repositories/fingerprint_repository.dart';
import 'package:borrowcircle/presentation/widgets/trust_dispute_widgets.dart';
import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';

class _StubItemRepo implements ItemRepository {
  bool shouldFail = false;
  String? lastSort;
  double? lastMaxPrice;
  bool? lastExam;
  final List<int> requestedPages = [];

  final List<ItemModel> _page1 = [
    const ItemModel(
      id: 1,
      title: 'Casio fx-991EX',
      ownerId: 10,
      ownerName: 'Nabin',
      perDayCharge: 20,
      pickupZone: 'Library',
      isExamEssential: true,
      ownerVerified: true,
      borrowCount: 7,
    ),
  ];

  final List<ItemModel> _page2 = [
    const ItemModel(
      id: 2,
      title: 'Arduino Uno Kit',
      ownerId: 11,
      ownerName: 'Melan',
      perDayCharge: 50,
    ),
  ];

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
  }) async {
    if (shouldFail) throw Exception('Offline');
    requestedPages.add(page);
    lastSort = sort;
    lastMaxPrice = maxPrice;
    lastExam = examEssential;
    if (page == 1) {
      return Paged(
        data: _page1,
        total: 2,
        page: 1,
        limit: 1,
        hasMore: true,
      );
    }
    return Paged(
      data: _page2,
      total: 2,
      page: 2,
      limit: 1,
      hasMore: false,
    );
  }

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
  }) => throw UnimplementedError();

  @override
  Future<void> deleteItem(int id) async {}

  @override
  Future<ItemModel> getItem(int id) async => _page1.first;

  @override
  Future<Paged<ItemModel>> getMyItems({int page = 1, int limit = 50}) async =>
      const Paged(data: [], total: 0, page: 1, limit: 50, hasMore: false);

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
  }) => throw UnimplementedError();
}

class _FakeAuthRepo implements AuthRepository {
  @override
  String? get accessToken => 't';
  @override
  UserModel? get currentUser => const UserModel(
    id: 1,
    fullName: 'Melan',
    email: 'melan@patancollege.edu.np',
    studentIdStatus: 'verified',
  );
  @override
  Future<UserModel> getMe() async => currentUser!;
  @override
  bool get isLoggedIn => true;
  @override
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  String? get refreshToken => 'r';
  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<UserModel?> restoreSession() async => currentUser;
  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? avatarPath,
  }) async => currentUser!;
}

class _SpyFingerprintRepo implements FingerprintRepository {
  int authCalls = 0;

  @override
  Future<bool> authenticate() async {
    authCalls++;
    return true;
  }

  @override
  Future<bool> canAuthenticate() async => true;

  @override
  Future<bool> isEnabled() async => true;

  @override
  Future<void> setEnabled(bool enabled) async {}
}

class _StubCommunityService extends CommunityService {
  _StubCommunityService(super.apiClient);

  final List<WantedRequestModel> _rows = [
    const WantedRequestModel(
      id: 10,
      requesterId: 2,
      requesterName: 'Nabin Dhakal',
      requesterStudentIdStatus: 'verified',
      title: 'Need Multimeter for Lab',
      category: 'Lab equipment',
      notes: 'For Tuesday lab',
    ),
  ];

  @override
  Future<List<WantedRequestModel>> getWanted({String? category}) async => _rows;
}

void main() {
  test('ItemViewModel caches items offline and handles pagination & filters', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = OfflineCacheService(prefs);
    final repo = _StubItemRepo();
    final vm = ItemViewModel(repo, cache);

    await vm.load();
    expect(vm.items.length, 1);
    expect(vm.isOffline, isFalse);
    expect(vm.hasMore, isTrue);

    await vm.loadMore();
    expect(vm.items.length, 2);
    expect(vm.hasMore, isFalse);

    await vm.setSort('most_borrowed');
    expect(repo.lastSort, 'most_borrowed');

    await vm.applyFilters(
      onlyAvailable: true,
      maxPrice: 100,
      onlyExamEssential: true,
    );
    expect(repo.lastMaxPrice, 100);
    expect(repo.lastExam, isTrue);

    // Clear filters and trigger offline failure to verify cached fallback.
    await vm.applyFilters(onlyAvailable: false);
    repo.shouldFail = true;
    await vm.load();
    expect(vm.isOffline, isTrue);
    expect(vm.items.isNotEmpty, isTrue);
    expect(vm.items.first.title, 'Casio fx-991EX');
  });

  test('Models parse overdue, trust, dispute, and wanted fields safely', () {
    final loan = LoanModel.fromJson({
      'id': 5,
      'request_id': 9,
      'item_id': 3,
      'borrower_id': 2,
      'owner_id': 1,
      'start_date': '2026-12-01',
      'end_date': '2026-12-02',
      'status': 'overdue',
      'stage': 'overdue',
      'late_days': 3,
      'late_fee': 90,
      'deposit_forfeited': 1,
    });
    expect(loan.lateDays, 3);
    expect(loan.lateFee, 90);
    expect(loan.depositForfeited, isTrue);

    final trust = TrustProfile.fromJson({
      'user_id': 1,
      'full_name': 'Nabin',
      'student_id_status': 'verified',
      'on_time_rate': 95,
      'trust_score': 92,
    });
    expect(trust.isStudentVerified, isTrue);
    expect(trust.trustScore, 92);

    final notifs = NotificationGenerator.generate(
      sent: const [],
      received: const [],
      activeBorrowing: [loan],
      activeLending: const [],
      unreadMessages: 2,
    );
    expect(notifs.any((n) => n.title == 'Overdue return'), isTrue);
    expect(notifs.any((n) => n.title == 'Unread messages'), isTrue);
  });

  testWidgets('TrustScoreCard and WantedBoardScreen render cleanly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(http.Client(), prefs);
    final auth = AuthViewModel(_FakeAuthRepo());
    await auth.tryAutoLogin();
    final community = CommunityViewModel(_StubCommunityService(api));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: community),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TrustScoreCard(
                  trust: TrustProfile(
                    userId: 1,
                    studentIdStatus: 'verified',
                    onTimeRate: 100,
                    completedLoans: 4,
                    trustScore: 95,
                  ),
                ),
                Expanded(child: WantedBoardScreen()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('95 / 100'), findsOneWidget);
    expect(find.text('Need Multimeter for Lab'), findsOneWidget);
  });

  testWidgets('SplashScreen goes to AuthScreen without auto-triggering fingerprint', (
    tester,
  ) async {
    final fpRepo = _SpyFingerprintRepo();
    final fpVm = FingerprintViewModel(fpRepo);
    final auth = AuthViewModel(_FakeAuthRepo());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: fpVm),
        ],
        child: const MaterialApp(home: SplashScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(fpRepo.authCalls, 0);
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Use fingerprint'), findsOneWidget);
  });

  testWidgets('ReceiptExportService.showCertificateDialog renders rich dynamic receipt UI', (
    tester,
  ) async {
    const loan = LoanModel(
      id: 4,
      requestId: 1,
      itemId: 2,
      borrowerId: 3,
      ownerId: 4,
      startDate: '2026-12-06',
      endDate: '2026-12-10',
      status: 'returned',
      stage: 'returned',
      itemTitle: 'Classic 350 bullet',
      borrowerName: 'Nabin Dhakal',
      ownerName: 'Melan Parajuli',
      depositAmount: 5000,
      rentalDays: 5,
      rentalTotal: 8000,
      insuranceAmount: 10000,
      rentalPaid: true,
      insurancePaid: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () => ReceiptExportService.showCertificateDialog(ctx, loan),
              child: const Text('Open receipt'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open receipt'));
    await tester.pumpAndSettle();

    expect(find.text('BorrowCircle'), findsOneWidget);
    expect(find.text('VERIFIED RETURN'), findsOneWidget);
    expect(find.text('BC1004'), findsOneWidget);
    expect(find.text('Loan Summary'), findsOneWidget);
    expect(find.text('Deposit & Charges'), findsOneWidget);
    expect(find.text('Classic 350 bullet'), findsOneWidget);
    expect(find.text('Download PDF'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
  });
}
