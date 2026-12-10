import '../../data/models/notification_model.dart';

/// Abstract contract for notification data access.
///
/// Notifications belong to exactly one user: every call is scoped by
/// [userId] so switching accounts on the same device never reveals another
/// person's inbox.
abstract class NotificationRepository {
  /// Loads the notifications that belong to [userId].
  Future<List<NotificationModel>> load(int userId);

  /// Saves [notifications] as the inbox of [userId].
  Future<void> save(int userId, List<NotificationModel> notifications);
}
