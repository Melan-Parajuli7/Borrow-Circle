/// Central location for all application-wide constants.
///
/// Holds the backend base URL, API endpoint paths, and local storage keys.
/// Update [baseUrl] to point to your running Node.js Express server.
class AppConstants {
  AppConstants._();

  /// Base URL of the Node.js Express backend.
  ///
  /// - Android emulator: `http://10.0.2.2:3000` (default)
  /// - iOS simulator:    `http://localhost:5000`
  /// - Physical device:  your computer's LAN IP, e.g.
  ///   `http://192.168.x.x:3000`
  static const String baseUrl = "https://borrow-circle-backend.cpnnabingovnp.workers.dev";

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
  static String requestChargesEndpoint(int requestId) =>
      '/requests/$requestId/charges';

  // ---- review endpoints ----
  static const String reviewsEndpoint = '/reviews';
  static const String receivedReviewsEndpoint = '/reviews/received';
  static const String givenReviewsEndpoint = '/reviews/given';
  static const String userReviewsEndpoint = '/reviews/user';

  // ---- chat endpoints ----
  static const String chatsEndpoint = '/chats';
  static const String myChatsEndpoint = '/chats/my';
  static String chatMessagesEndpoint(int id) => '/chats/$id/messages';
  static String chatStreamEndpoint(int id) => '/chats/$id/stream';
  static String chatReadEndpoint(int id) => '/chats/$id/read';
  static String startLoanChatEndpoint(int loanId) => '/chats/loan/$loanId';
  static const String startAdminChatEndpoint = '/chats/admin';

  // ---- trust, safety, disputes & growth endpoints ----
  static const String uploadStudentIdEndpoint = '/users/me/student-id';
  static const String blockedUsersEndpoint = '/users/me/blocked';
  static String userTrustEndpoint(int userId) => '/users/$userId/trust';
  static String reportUserEndpoint(int userId) => '/users/$userId/report';
  static String blockUserEndpoint(int userId) => '/users/$userId/block';
  static String loanHandoverPhotoEndpoint(int loanId) =>
      '/loans/$loanId/handover-photo';
  static String loanReturnPhotoEndpoint(int loanId) =>
      '/loans/$loanId/return-photo';
  static String loanDisputesEndpoint(int loanId) => '/loans/$loanId/disputes';
  static String loanDisputeEndpoint(int loanId) => '/loans/$loanId/dispute';
  static const String wantedEndpoint = '/wanted';

  /// SharedPreferences key under which the JWT access token is stored.
  static const String tokenKey = 'accessToken';

  /// SharedPreferences key under which the JWT refresh token is stored.
  static const String refreshTokenKey = 'refreshToken';

  /// SharedPreferences key holding the refresh token reserved for biometric
  /// unlock after logging out.
  static const String biometricRefreshTokenKey = 'biometric_refresh_token';

  /// SharedPreferences key tracking whether fingerprint login is enabled.
  static const String fingerprintEnabledKey = 'fingerprint_login_enabled';

  /// Google Maps API key (from madpcpsgit2026).
  static const String mapsApiKey = 'AIzaSyDmMzGmGbjESph5OSbXVTktwB3OkVd6W18';
}
