import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../data/models/admin_chat.dart';
import '../../data/models/admin_item.dart';
import '../../data/models/admin_loan.dart';
import '../../data/models/admin_review.dart';
import '../../data/models/admin_request.dart';
import '../../data/models/admin_stats.dart';
import '../../data/models/admin_user.dart';
import '../../data/models/paged.dart';
import 'admin_repository.dart';

/// Concrete implementation of [AdminRepository] backed by the Express API.
///
/// Every call goes through the shared [ApiClient], which attaches the session
/// cookies and transparently refreshes an expired token — the same networking
/// stack the mobile app uses. No separate admin auth or token type exists;
/// admins are ordinary `users` rows with `role = 'admin'`.
class AdminRepositoryImpl implements AdminRepository {
  /// API client used to make authenticated HTTP requests.
  final ApiClient _apiClient;

  /// Creates an [AdminRepositoryImpl] with the given [apiClient].
  AdminRepositoryImpl(this._apiClient);

  @override
  Future<AdminStats> getDashboardStats() async {
    final json = await _apiClient.get(AppConstants.adminDashboardStatsEndpoint);
    return AdminStats.fromJson(json['stats'] as Map<String, dynamic>);
  }

  // ---------------- users ----------------

  @override
  Future<Paged<AdminUser>> getUsers({
    String? search,
    String? role,
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminUsersEndpoint,
      query: {
        'search': search,
        'role': role,
        'page': page,
        'limit': limit,
      },
    );
    return Paged<AdminUser>.fromJson(json, 'users', AdminUser.fromJson);
  }

  @override
  Future<AdminUser> getUser(int id) async {
    final json = await _apiClient.get(AppConstants.adminUserEndpoint(id));
    return AdminUser.fromJson(json['user'] as Map<String, dynamic>);
  }

  @override
  Future<AdminItem> getItem(int id) async {
    // Admins read any listing through the regular items endpoint.
    final json = await _apiClient.get('/items/$id');
    return AdminItem.fromJson(json['item'] as Map<String, dynamic>);
  }

  @override
  Future<AdminRequest> getRequest(int id) async {
    // Admins read any request through the regular requests endpoint.
    final json = await _apiClient.get('/requests/$id');
    return AdminRequest.fromJson(json['request'] as Map<String, dynamic>);
  }

  @override
  Future<AdminLoan> getLoan(int id) async {
    // Admins read any loan through the regular loans endpoint.
    final json = await _apiClient.get('/loans/$id');
    return AdminLoan.fromJson(json['loan'] as Map<String, dynamic>);
  }

  @override
  Future<AdminUser> updateUserRole(int id, String role) async {
    final json = await _apiClient.patch(
      AppConstants.adminUserRoleEndpoint(id),
      body: {'role': role},
    );
    return AdminUser.fromJson(json['user'] as Map<String, dynamic>);
  }

  @override
  Future<void> deleteUser(int id) async {
    await _apiClient.delete(AppConstants.adminUserEndpoint(id));
  }

  // ---------------- items ----------------

  @override
  Future<Paged<AdminItem>> getItems({
    String? search,
    String? category,
    String? condition,
    bool? available,
    int? ownerId,
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminItemsEndpoint,
      query: {
        'search': search,
        'category': category,
        'condition': condition,
        'available': available,
        'owner_id': ownerId,
        'page': page,
        'limit': limit,
      },
    );
    return Paged<AdminItem>.fromJson(json, 'items', AdminItem.fromJson);
  }

  @override
  Future<void> deleteItem(int id) async {
    await _apiClient.delete(AppConstants.adminItemEndpoint(id));
  }

  // ---------------- borrow requests ----------------

  @override
  Future<Paged<AdminRequest>> getRequests({
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminRequestsEndpoint,
      query: {
        'status': status,
        'search': search,
        'page': page,
        'limit': limit,
      },
    );
    return Paged<AdminRequest>.fromJson(json, 'requests', AdminRequest.fromJson);
  }

  @override
  Future<AdminRequest> approveRequest(int id) async {
    final json = await _apiClient.patch(
      AppConstants.adminApproveRequestEndpoint(id),
    );
    return AdminRequest.fromJson(json['request'] as Map<String, dynamic>);
  }

  @override
  Future<AdminRequest> rejectRequest(int id) async {
    final json = await _apiClient.patch(
      AppConstants.adminRejectRequestEndpoint(id),
    );
    return AdminRequest.fromJson(json['request'] as Map<String, dynamic>);
  }

  // ---------------- loans ----------------

  @override
  Future<Paged<AdminLoan>> getLoans({
    String? status,
    String? stage,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminLoansEndpoint,
      query: {
        'status': status,
        'stage': stage,
        'search': search,
        'page': page,
        'limit': limit,
      },
    );
    return Paged<AdminLoan>.fromJson(json, 'loans', AdminLoan.fromJson);
  }

  // ---------------- reviews ----------------

  @override
  Future<Paged<AdminReview>> getReviews({
    int? rating,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminReviewsEndpoint,
      query: {
        'rating': rating,
        'search': search,
        'page': page,
        'limit': limit,
      },
    );
    return Paged<AdminReview>.fromJson(json, 'reviews', AdminReview.fromJson);
  }

  @override
  Future<AdminReview> getReview(int id) async {
    final json = await _apiClient.get(AppConstants.adminReviewEndpoint(id));
    return AdminReview.fromJson(json['review'] as Map<String, dynamic>);
  }

  @override
  Future<void> deleteReview(int id) async {
    await _apiClient.delete(AppConstants.adminReviewEndpoint(id));
  }

  // ---------------- support chats ----------------

  @override
  Future<Paged<AdminSupportChat>> getSupportChats({
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminSupportChatsEndpoint,
      query: {'page': page, 'limit': limit},
    );
    return Paged<AdminSupportChat>.fromJson(
      json,
      'conversations',
      AdminSupportChat.fromJson,
    );
  }

  @override
  Future<Paged<AdminChatMessage>> getSupportChatMessages(
    int conversationId, {
    int page = 1,
    int limit = 50,
  }) async {
    final json = await _apiClient.get(
      AppConstants.adminSupportChatMessagesEndpoint(conversationId),
      query: {'page': page, 'limit': limit},
    );
    return Paged<AdminChatMessage>.fromJson(
      json,
      'messages',
      AdminChatMessage.fromJson,
    );
  }

  @override
  Future<AdminChatMessage> sendSupportMessage(
    int conversationId,
    String text,
  ) async {
    final json = await _apiClient.post(
      AppConstants.adminSupportChatMessagesEndpoint(conversationId),
      body: {'text': text},
    );
    return AdminChatMessage.fromJson(json['message'] as Map<String, dynamic>);
  }
}
