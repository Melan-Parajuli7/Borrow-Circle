import 'package:flutter/foundation.dart';

/// Central location for all application-wide constants.
///
/// Holds the backend base URL, API endpoint paths, and local storage keys.
/// Update [baseUrl] to point to your running Node.js Express server.
class AppConstants {
  AppConstants._();

  /// Base URL of the Node.js Express backend.
  ///
  /// On the web the browser talks to `localhost`, while the Android emulator
  /// reaches the host through `10.0.2.2`. Mobile targets keep the emulator
  /// address so nothing changes for the phone app.
  ///
  /// - Android emulator: `http://10.0.2.2:3000` (default)
  /// - iOS simulator:    `http://localhost:5000`
  /// - Physical device:  your computer's LAN IP, e.g.
  ///   `http://192.168.x.x:3000`
  /// - Flutter web:      same host as the page, on port `3000`
  static String get baseUrl =>
      kIsWeb ? Uri.base.replace(port: 3000).origin : 'http://10.0.2.2:3000';

  /// Base path for all API endpoints.
  static const String apiPrefix = '/api';

  // ---- auth endpoints ----
  static const String registerEndpoint = '/users/register';
  static const String loginEndpoint = '/users/login';
  static const String logoutEndpoint = '/users/logout';
  static const String meEndpoint = '/users/me';
  static const String refreshEndpoint = '/users/refresh';

  // ---- item endpoints ----
  static const String itemsEndpoint = '/items';
  static const String myItemsEndpoint = '/items/my';

  // ---- request endpoints ----
  static const String requestsEndpoint = '/requests';
  static const String myRequestsEndpoint = '/requests/my';
  static const String incomingRequestsEndpoint = '/requests/incoming';

  // ---- loan endpoints ----
  static const String loansEndpoint = '/loans';
  static const String borrowingEndpoint = '/loans/borrowing';
  static const String lendingEndpoint = '/loans/lending';

  // ---- deposit & insurance endpoints ----
  static String loanChargesEndpoint(int loanId) => '/loans/$loanId/charges';
  static String payLoanDepositEndpoint(int loanId) => '/loans/$loanId/deposit';

  /// Per-day rent of the loan, paid once the deposit is secured.
  static String payLoanRentalEndpoint(int loanId) => '/loans/$loanId/rental';
  static String payLoanInsuranceEndpoint(int loanId) =>
      '/loans/$loanId/insurance';
  static String refundLoanDepositEndpoint(int loanId) =>
      '/loans/$loanId/refund-deposit';
  static String esewaInitiateEndpoint(int loanId) =>
      '/loans/$loanId/esewa/initiate';
  static String esewaVerifyEndpoint(int loanId) =>
      '/loans/$loanId/esewa/verify';
  static String esewaCancelEndpoint(int loanId) =>
      '/loans/$loanId/esewa/cancel';
  static String requestChargesEndpoint(int requestId) =>
      '/requests/$requestId/charges';

  // ---- review endpoints ----
  static const String reviewsEndpoint = '/reviews';
  static const String receivedReviewsEndpoint = '/reviews/received';
  static const String givenReviewsEndpoint = '/reviews/given';
  static const String userReviewsEndpoint = '/reviews/user';

  // ---- chat endpoints ----
  /// The signed-in user's conversation list (backend: GET /chats/my).
  static const String chatsEndpoint = '/chats/my';
  static String chatMessagesEndpoint(int id) => '/chats/$id/messages';
  static String chatReadEndpoint(int id) => '/chats/$id/read';
  static String startLoanChatEndpoint(int loanId) => '/chats/loan/$loanId';
  static const String startAdminChatEndpoint = '/chats/admin';

  // ---- admin endpoints (Flutter web admin only) ----
  /// Dashboard counters.
  static const String adminDashboardStatsEndpoint = '/admin/dashboard/stats';

  /// User management.
  static const String adminUsersEndpoint = '/admin/users';
  static String adminUserEndpoint(int id) => '/admin/users/$id';
  static String adminUserRoleEndpoint(int id) => '/admin/users/$id/role';

  /// Item management.
  static const String adminItemsEndpoint = '/admin/items';
  static String adminItemEndpoint(int id) => '/admin/items/$id';

  /// Borrow request management.
  static const String adminRequestsEndpoint = '/admin/requests';
  static String adminRequestEndpoint(int id) => '/admin/requests/$id';
  static String adminApproveRequestEndpoint(int id) =>
      '/admin/requests/$id/approve';
  static String adminRejectRequestEndpoint(int id) =>
      '/admin/requests/$id/reject';

  /// Loan management (read-only for admins).
  static const String adminLoansEndpoint = '/admin/loans';

  /// Review management.
  static const String adminReviewsEndpoint = '/admin/reviews';
  static String adminReviewEndpoint(int id) => '/admin/reviews/$id';

  /// Admin support chats.
  static const String adminSupportChatsEndpoint = '/admin/support-chats';
  static String adminSupportChatMessagesEndpoint(int id) =>
      '/admin/support-chats/$id/messages';

  /// SharedPreferences key under which the JWT access token is stored.
  static const String tokenKey = 'accessToken';

  /// SharedPreferences key under which the JWT refresh token is stored.
  static const String refreshTokenKey = 'refreshToken';

  /// Google Maps API key (from madpcpsgit2026).
  static const String mapsApiKey = 'AIzaSyDmMzGmGbjESph5OSbXVTktwB3OkVd6W18';
}
