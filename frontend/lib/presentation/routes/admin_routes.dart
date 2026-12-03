import 'package:flutter/material.dart';

import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/admin_item_detail_screen.dart';
import '../screens/admin/admin_items_screen.dart';
import '../screens/admin/admin_loan_detail_screen.dart';
import '../screens/admin/admin_loans_screen.dart';
import '../screens/admin/admin_login_screen.dart';
import '../screens/admin/admin_review_detail_screen.dart';
import '../screens/admin/admin_reviews_screen.dart';
import '../screens/admin/admin_request_detail_screen.dart';
import '../screens/admin/admin_requests_screen.dart';
import '../screens/admin/admin_support_chat_detail_screen.dart';
import '../screens/admin/admin_support_chats_screen.dart';
import '../screens/admin/admin_user_detail_screen.dart';
import '../screens/admin/admin_users_screen.dart';

/// Named routes of the web-only admin dashboard.
///
/// The admin is a separate feature from the mobile app: it has its own login
/// route (`/admin/login`) and its own guarded pages (`/admin/*`). The mobile
/// login route (`/auth`) and the phone navigation are untouched — no admin
/// screen is added to the mobile UI. Both frontends talk to the same
/// `/api/users/*` auth endpoints; admins are ordinary `users` rows with
/// `role = 'admin'`.
class AdminRoutes {
  AdminRoutes._();

  /// Admin dashboard root — redirects to the admin login screen.
  static const String root = '/admin';

  /// Public admin login screen (session restore included).
  static const String login = '/admin/login';

  /// Guarded admin pages — reachable only when `role == 'admin'`.
  static const String dashboard = '/admin/dashboard';
  static const String users = '/admin/users';
  static const String userDetail = '/admin/user-detail';
  static const String items = '/admin/items';
  static const String itemDetail = '/admin/item-detail';
  static const String requests = '/admin/requests';
  static const String requestDetail = '/admin/request-detail';
  static const String loans = '/admin/loans';
  static const String loanDetail = '/admin/loan-detail';
  static const String reviews = '/admin/reviews';
  static const String reviewDetail = '/admin/review-detail';
  static const String supportChats = '/admin/support-chats';
  static const String supportChatDetail = '/admin/support-chat-detail';

  /// Map of admin route names to their widget builders. Intended to be
  /// merged into `MaterialApp.routes` alongside the mobile `AppRoutes.routes`.
  static Map<String, WidgetBuilder> get routes => {
    login: (_) => const AdminLoginScreen(),
    dashboard: (_) => const AdminDashboardScreen(),
    users: (_) => const AdminUsersScreen(),
    userDetail: (_) => const AdminUserDetailScreen(),
    items: (_) => const AdminItemsScreen(),
    itemDetail: (_) => const AdminItemDetailScreen(),
    requests: (_) => const AdminRequestsScreen(),
    requestDetail: (_) => const AdminRequestDetailScreen(),
    loans: (_) => const AdminLoansScreen(),
    loanDetail: (_) => const AdminLoanDetailScreen(),
    reviews: (_) => const AdminReviewsScreen(),
    reviewDetail: (_) => const AdminReviewDetailScreen(),
    supportChats: (_) => const AdminSupportChatsScreen(),
    supportChatDetail: (_) => const AdminSupportChatDetailScreen(),
  };
}
