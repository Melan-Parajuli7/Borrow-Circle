import '../../data/models/admin_chat.dart';
import '../../data/models/admin_item.dart';
import '../../data/models/admin_loan.dart';
import '../../data/models/admin_review.dart';
import '../../data/models/admin_request.dart';
import '../../data/models/admin_stats.dart';
import '../../data/models/admin_user.dart';
import '../../data/models/paged.dart';

/// Abstract contract for admin data access.
///
/// Mirrors the backend's `admin.services.js` layer: business rules and
/// validation live here, while raw HTTP is delegated to [ApiClient] through a
/// concrete implementation. Every admin screen talks to the backend through
/// this contract.
abstract class AdminRepository {
  /// Platform-wide counters for the dashboard.
  Future<AdminStats> getDashboardStats();

  /// ---- users ----

  /// Fetches a paginated list of accounts, optionally filtered by search
  /// term and role.
  Future<Paged<AdminUser>> getUsers({
    String? search,
    String? role,
    int page = 1,
    int limit = 20,
  });

  /// Fetches a single account by ID.
  Future<AdminUser> getUser(int id);

  /// Fetches a single listing (any listing is readable by an admin).
  Future<AdminItem> getItem(int id);

  /// Fetches a single request (any request is readable by an admin).
  Future<AdminRequest> getRequest(int id);

  /// Fetches a single loan (read-only for admins).
  Future<AdminLoan> getLoan(int id);

  /// Changes the role of [id] to [role] (`'user'` or `'admin'`).
  ///
  /// Refuses to change the caller's own role — that is enforced by the
  /// backend, too.
  Future<AdminUser> updateUserRole(int id, String role);

  /// Deletes [id]. Fails when the account has loan history.
  Future<void> deleteUser(int id);

  /// ---- items ----

  /// Fetches a paginated list of listings with optional filters.
  Future<Paged<AdminItem>> getItems({
    String? search,
    String? category,
    String? condition,
    bool? available,
    int? ownerId,
    int page = 1,
    int limit = 20,
  });

  /// Deletes [id]. Fails when the item has loan history.
  Future<void> deleteItem(int id);

  /// ---- borrow requests ----

  /// Fetches a paginated list of requests, optionally filtered by status.
  Future<Paged<AdminRequest>> getRequests({
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  });

  /// Approves a pending request (admin override).
  Future<AdminRequest> approveRequest(int id);

  /// Rejects a pending request.
  Future<AdminRequest> rejectRequest(int id);

  /// ---- loans ----

  /// Fetches a paginated list of loans, optionally filtered by status/stage.
  Future<Paged<AdminLoan>> getLoans({
    String? status,
    String? stage,
    String? search,
    int page = 1,
    int limit = 20,
  });

  /// ---- reviews ----

  /// Fetches a paginated list of reviews, optionally filtered by rating.
  Future<Paged<AdminReview>> getReviews({
    int? rating,
    String? search,
    int page = 1,
    int limit = 20,
  });

  /// Fetches a single review by ID.
  Future<AdminReview> getReview(int id);

  /// Deletes a review for moderation.
  Future<void> deleteReview(int id);

  /// ---- support chats ----

  /// Fetches the support conversations (threads an admin takes part in).
  Future<Paged<AdminSupportChat>> getSupportChats({
    int page = 1,
    int limit = 20,
  });

  /// Fetches a page of messages in [conversationId].
  Future<Paged<AdminChatMessage>> getSupportChatMessages(
    int conversationId, {
    int page = 1,
    int limit = 50,
  });

  /// Sends an admin reply to [conversationId].
  Future<AdminChatMessage> sendSupportMessage(
    int conversationId,
    String text,
  );
}
