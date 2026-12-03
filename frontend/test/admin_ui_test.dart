import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:borrowcircle/data/models/admin_chat.dart';
import 'package:borrowcircle/data/models/admin_item.dart';
import 'package:borrowcircle/data/models/admin_loan.dart';
import 'package:borrowcircle/data/models/admin_request.dart';
import 'package:borrowcircle/data/models/admin_review.dart';
import 'package:borrowcircle/data/models/admin_stats.dart';
import 'package:borrowcircle/data/models/admin_user.dart';
import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/models/paged.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/account_repository.dart';
import 'package:borrowcircle/data/repositories/admin_repository.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';
import 'package:borrowcircle/presentation/routes/admin_routes.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_dashboard_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_item_detail_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_items_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_loan_detail_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_loans_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_login_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_request_detail_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_requests_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_review_detail_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_reviews_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_support_chat_detail_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_support_chats_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_user_detail_screen.dart';
import 'package:borrowcircle/presentation/screens/admin/admin_users_screen.dart';
import 'package:borrowcircle/presentation/theme/app_theme.dart';
import 'package:borrowcircle/presentation/viewmodels/account_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_dashboard_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_items_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_loans_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_requests_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_reviews_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_support_chats_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/admin_users_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._user);

  final UserModel? _user;

  @override
  UserModel? get currentUser => _user;
  @override
  String? get accessToken => _user == null ? null : 'tok';
  @override
  String? get refreshToken => _user == null ? null : 'ref';
  @override
  bool get isLoggedIn => _user != null;
  @override
  Future<UserModel?> restoreSession() async => _user;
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
  Future<UserModel> getMe() async => _user!;
  @override
  Future<void> logout() async {}
  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? avatarPath,
  }) async => throw UnimplementedError();
}

class _FakeAccountRepository implements AccountRepository {
  String _mode = 'light';
  String _spot = '';
  bool _notifications = true;
  bool _hideContact = false;

  @override
  Future<bool> notificationsEnabled() async => _notifications;
  @override
  Future<void> setNotificationsEnabled(bool enabled) async =>
      _notifications = enabled;
  @override
  Future<String> themeMode() async => _mode;
  @override
  Future<void> setThemeMode(String value) async => _mode = value;
  @override
  Future<String> handoverSpot() async => _spot;
  @override
  Future<void> setHandoverSpot(String value) async => _spot = value;
  @override
  Future<bool> hideContactInfo() async => _hideContact;
  @override
  Future<void> setHideContactInfo(bool value) async => _hideContact = value;
}

class _FakeAdminRepository implements AdminRepository {
  @override
  Future<AdminStats> getDashboardStats() async => const AdminStats(
    totalUsers: 42,
    totalAdmins: 2,
    totalItems: 18,
    availableItems: 14,
    totalRequests: 9,
    pendingRequests: 3,
    totalLoans: 12,
    activeLoans: 4,
    returnedLoans: 8,
    totalReviews: 15,
    totalMessages: 88,
    supportChats: 5,
    supportUnread: 2,
  );

  @override
  Future<Paged<AdminUser>> getUsers({
    String? search,
    String? role,
    int page = 1,
    int limit = 20,
  }) async => Paged(
    data: [
      AdminUser(
        id: 1,
        fullName: 'Aarav Shrestha',
        email: 'aarav@patancollege.edu.np',
        role: 'user',
        createdAt: DateTime(2026, 5, 10),
        itemsCount: 3,
        requestsCount: 2,
        loansCount: 1,
      ),
    ],
    total: 1,
    page: page,
    limit: limit,
    hasMore: false,
  );

  @override
  Future<AdminUser> getUser(int id) async => AdminUser(
    id: id,
    fullName: 'Aarav Shrestha',
    email: 'aarav@patancollege.edu.np',
    role: 'user',
    createdAt: DateTime(2026, 5, 10),
    itemsCount: 3,
    requestsCount: 2,
    loansCount: 1,
  );
  @override
  Future<AdminUser> updateUserRole(int id, String role) async =>
      throw UnimplementedError();
  @override
  Future<void> deleteUser(int id) async {}

  @override
  Future<Paged<AdminItem>> getItems({
    String? search,
    String? category,
    String? condition,
    bool? available,
    int? ownerId,
    int page = 1,
    int limit = 20,
  }) async => Paged<AdminItem>.fromJson(
    {
      'items': [
        {
          'id': 1,
          'title': 'Canon DSLR Camera',
          'description': 'A good DSLR for events and trips.',
          'category': 'electronics',
          'condition': 'good',
          'image_url': null,
          'is_group_item': 0,
          'group_name': null,
          'is_available': 1,
          'owner_id': 2,
          'item_value': 60000,
          'deposit_amount': 5000,
          'per_day_charge': 800,
          'insurance_amount': 200,
          'insurance_type': 'per_week',
          'created_at': '2026-12-03T11:13:28.549Z',
          'owner_name': 'Milan',
          'owner_avatar': null,
        },
        {
          'id': 33,
          'title': 'Cx',
          'description': null,
          'category': null,
          'condition': 'good',
          'image_url': null,
          'is_group_item': 0,
          'group_name': null,
          'is_available': 1,
          'owner_id': 38,
          'item_value': 1000,
          'deposit_amount': 0,
          'per_day_charge': 0,
          'insurance_amount': 0,
          'insurance_type': 'per_loan',
          'created_at': '2026-12-03 11:15:11',
          'owner_name': 'O',
          'owner_avatar': null,
        },
      ],
      'total': 2,
      'page': page,
      'limit': limit,
      'totalPages': 1,
    },
    'items',
    AdminItem.fromJson,
  );

  @override
  Future<AdminItem> getItem(int id) async => AdminItem(
    id: id,
    title: 'Casio fx-991EX Calculator',
    description: 'Scientific calculator for engineering exams',
    category: 'Study essentials',
    condition: 'like_new',
    ownerId: 1,
    ownerName: 'Aarav Shrestha',
    isAvailable: true,
    itemValue: 2500,
    depositAmount: 500,
    perDayCharge: 25,
    insuranceAmount: 50,
    createdAt: DateTime(2026, 6, 1),
  );
  @override
  Future<void> deleteItem(int id) async {}

  @override
  Future<Paged<AdminRequest>> getRequests({
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  }) async => Paged(
    data: [
      AdminRequest(
        id: 20,
        itemId: 10,
        itemTitle: 'Casio fx-991EX Calculator',
        requesterId: 2,
        requesterName: 'Sita Gurung',
        startDate: '2026-10-05',
        endDate: '2026-10-09',
        status: 'pending',
        createdAt: DateTime(2026, 10, 1),
      ),
    ],
    total: 1,
    page: page,
    limit: limit,
    hasMore: false,
  );

  @override
  Future<AdminRequest> getRequest(int id) async => AdminRequest(
    id: id,
    itemId: 10,
    itemTitle: 'Casio fx-991EX Calculator',
    requesterId: 2,
    requesterName: 'Sita Gurung',
    startDate: '2026-10-05',
    endDate: '2026-10-09',
    message: 'Need for midterms',
    status: 'pending',
    createdAt: DateTime(2026, 10, 1),
  );
  @override
  Future<AdminRequest> approveRequest(int id) async =>
      throw UnimplementedError();
  @override
  Future<AdminRequest> rejectRequest(int id) async =>
      throw UnimplementedError();

  @override
  Future<Paged<AdminLoan>> getLoans({
    String? status,
    String? stage,
    String? search,
    int page = 1,
    int limit = 20,
  }) async => Paged(
    data: [
      AdminLoan(
        id: 30,
        itemId: 10,
        itemTitle: 'Casio fx-991EX Calculator',
        borrowerId: 2,
        borrowerName: 'Sita Gurung',
        ownerId: 1,
        ownerName: 'Aarav Shrestha',
        startDate: '2026-10-05',
        endDate: '2026-10-09',
        status: 'active',
        stage: 'on_loan',
        createdAt: DateTime(2026, 10, 5),
      ),
    ],
    total: 1,
    page: page,
    limit: limit,
    hasMore: false,
  );

  @override
  Future<AdminLoan> getLoan(int id) async => AdminLoan(
    id: id,
    itemId: 10,
    itemTitle: 'Casio fx-991EX Calculator',
    borrowerId: 2,
    borrowerName: 'Sita Gurung',
    ownerId: 1,
    ownerName: 'Aarav Shrestha',
    startDate: '2026-10-05',
    endDate: '2026-10-09',
    handoverCode: '482910',
    status: 'active',
    stage: 'on_loan',
    createdAt: DateTime(2026, 10, 5),
  );

  @override
  Future<Paged<AdminReview>> getReviews({
    int? rating,
    String? search,
    int page = 1,
    int limit = 20,
  }) async => Paged<AdminReview>.fromJson(
    {
      'reviews': [
        {
          'id': 3,
          'loan_id': 2,
          'reviewer_id': 2,
          'reviewee_id': 3,
          'rating': 4,
          'comment': 'Good projector, a bit dim.',
          'created_at': '2026-12-03T11:13:28.549Z',
          'reviewer_name': 'Milan',
          'reviewee_name': 'Sulabh',
          'item_title': 'Epson Projector',
        },
      ],
      'total': 1,
      'page': page,
      'limit': limit,
    },
    'reviews',
    AdminReview.fromJson,
  );

  @override
  Future<AdminReview> getReview(int id) async => AdminReview(
    id: id,
    loanId: 30,
    itemId: 10,
    itemTitle: 'Casio fx-991EX Calculator',
    reviewerId: 2,
    reviewerName: 'Sita Gurung',
    revieweeId: 1,
    revieweeName: 'Aarav Shrestha',
    rating: 5,
    comment: 'Worked great for my exam!',
    createdAt: DateTime(2026, 10, 10),
  );
  @override
  Future<void> deleteReview(int id) async {}

  @override
  Future<Paged<AdminSupportChat>> getSupportChats({
    int page = 1,
    int limit = 20,
  }) async => Paged(
    data: [
      AdminSupportChat(
        id: 50,
        participantId: 2,
        participantName: 'Sita Gurung',
        lastMessage: 'Need help with deposit refund',
        lastMessageAt: DateTime.now().subtract(const Duration(minutes: 10)),
        unreadCount: 2,
        createdAt: DateTime(2026, 10, 10),
      ),
    ],
    total: 1,
    page: page,
    limit: limit,
    hasMore: false,
  );

  @override
  Future<Paged<AdminChatMessage>> getSupportChatMessages(
    int conversationId, {
    int page = 1,
    int limit = 50,
  }) async => Paged<AdminChatMessage>.fromJson(
    {
      'messages': [
        {
          'id': 5,
          'conversation_id': conversationId,
          'sender_id': 4,
          'text': 'Hi, how do I list an item?',
          'is_read': 1,
          'created_at': '2026-11-20T10:00:00Z',
          'sender_name': 'Nabin',
          'sender_avatar': null,
        },
        {
          'id': 21,
          'conversation_id': conversationId,
          'sender_id': 4,
          'text': 'hello',
          'is_read': 1,
          'created_at': '2026-12-03 13:07:43',
          'sender_name': 'Nabin',
          'sender_avatar': null,
        },
      ],
      'total': 2,
      'page': page,
      'limit': limit,
      'totalPages': 1,
    },
    'messages',
    AdminChatMessage.fromJson,
  );

  @override
  Future<AdminChatMessage> sendSupportMessage(
    int conversationId,
    String text,
  ) async => throw UnimplementedError();
}

Widget _wrapAdmin(
  Widget child, {
  UserModel? user,
  bool loggedOut = false,
  ThemeData? theme,
}) {
  final adminRepo = _FakeAdminRepository();
  final authVm = AuthViewModel(
    _FakeAuthRepository(
      loggedOut
          ? null
          : (user ??
              const UserModel(
                id: 99,
                fullName: 'Portal Admin',
                email: 'admin@patancollege.edu.np',
                role: 'admin',
              )),
    ),
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: authVm),
      ChangeNotifierProvider(
        create: (_) => AccountViewModel(_FakeAccountRepository()),
      ),
      ChangeNotifierProvider(
        create: (_) => AdminDashboardViewModel(adminRepo),
      ),
      ChangeNotifierProvider(create: (_) => AdminUsersViewModel(adminRepo)),
      ChangeNotifierProvider(create: (_) => AdminItemsViewModel(adminRepo)),
      ChangeNotifierProvider(create: (_) => AdminRequestsViewModel(adminRepo)),
      ChangeNotifierProvider(create: (_) => AdminLoansViewModel(adminRepo)),
      ChangeNotifierProvider(create: (_) => AdminReviewsViewModel(adminRepo)),
      ChangeNotifierProvider(
        create: (_) => AdminSupportChatsViewModel(adminRepo),
      ),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      routes: AdminRoutes.routes,
      home: child,
    ),
  );
}

void main() {
  testWidgets('AdminLoginScreen renders cleanly in light and dark mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        _wrapAdmin(
          const AdminLoginScreen(),
          loggedOut: true,
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Good to see you.'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Sign up'), findsNothing);
      expect(find.text('Create an account'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'AdminDashboardScreen renders stats, attention bar, and tables without overflow',
    (tester) async {
      for (final size in const [
        Size(1280, 900),
        Size(800, 800),
        Size(480, 800),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_wrapAdmin(const AdminDashboardScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Dashboard'), findsWidgets);
        expect(find.text('Quick workspace shortcuts'), findsOneWidget);
        expect(find.text('42'), findsWidgets);
        expect(find.text('Newest users'), findsOneWidget);
        expect(find.text('3 pending requests'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      tester.view.reset();
    },
  );

  testWidgets('Dashboard section chips filter visible activity panels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapAdmin(const AdminDashboardScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Newest users'), findsOneWidget);
    expect(find.text('Newest requests'), findsOneWidget);

    await tester.tap(find.text('Operations'));
    await tester.pumpAndSettle();

    expect(find.text('Newest requests'), findsOneWidget);
    expect(find.text('Newest loans'), findsOneWidget);
    expect(find.text('Newest users'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('All admin list screens render tables and filters without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final screens = <Widget>[
      const AdminUsersScreen(),
      const AdminItemsScreen(),
      const AdminRequestsScreen(),
      const AdminLoansScreen(),
      const AdminReviewsScreen(),
      const AdminSupportChatsScreen(),
    ];

    for (final screen in screens) {
      await tester.pumpWidget(_wrapAdmin(screen));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('All admin detail screens render cleanly without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final builders = <Widget Function()>[
      () => const AdminUserDetailScreen(),
      () => const AdminItemDetailScreen(),
      () => const AdminRequestDetailScreen(),
      () => const AdminLoanDetailScreen(),
      () => const AdminReviewDetailScreen(),
      () => const AdminSupportChatDetailScreen(),
    ];

    for (final build in builders) {
      final adminRepo = _FakeAdminRepository();
      final authVm = AuthViewModel(
        _FakeAuthRepository(
          const UserModel(
            id: 99,
            fullName: 'Portal Admin',
            email: 'admin@patancollege.edu.np',
            role: 'admin',
          ),
        ),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider(
              create: (_) => AccountViewModel(_FakeAccountRepository()),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminDashboardViewModel(adminRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminUsersViewModel(adminRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminItemsViewModel(adminRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminRequestsViewModel(adminRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminLoansViewModel(adminRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminReviewsViewModel(adminRepo),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminSupportChatsViewModel(adminRepo),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            routes: AdminRoutes.routes,
            onGenerateRoute: (_) => MaterialPageRoute(
              settings: const RouteSettings(arguments: 1),
              builder: (_) => build(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
