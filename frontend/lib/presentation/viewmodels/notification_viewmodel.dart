import '../../data/models/notification_model.dart';
import '../../data/repositories/notification_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for notification management.
///
/// Holds the in-app notifications of the signed-in user and delegates
/// persistence to [NotificationRepository]. The inbox is keyed by user id, so
/// signing out and signing in as somebody else never shows the previous
/// account's notifications.
class NotificationViewModel extends BaseViewModel {
  /// Creates a [NotificationViewModel] backed by [repository].
  NotificationViewModel(this._repository);

  /// Repository used to load and save notifications.
  final NotificationRepository _repository;

  final List<NotificationModel> _notifications = [];

  /// Id of the user whose inbox is currently loaded, or null when signed out.
  int? _userId;

  /// Invalidates an in-flight [load] when the account changes or logs out.
  int _loadToken = 0;

  /// All notifications for the current user.
  List<NotificationModel> get notifications => _notifications;

  /// Id of the user whose inbox is loaded, or null when signed out.
  int? get userId => _userId;

  /// Number of unread notifications.
  int get unreadCount =>
      _notifications.where((notification) => !notification.isRead).length;

  /// Loads the notifications that belong to [userId].
  ///
  /// Any inbox from a previous account is replaced immediately, so switching
  /// users never shows stale rows while the read is in flight.
  Future<void> load(int userId) async {
    final token = ++_loadToken;
    _userId = userId;
    _notifications.clear();
    await runWithLoading(() async {
      final stored = await _repository.load(userId);
      // A logout or account switch may have happened while the read was in
      // flight; in that case the result belongs to nobody who is signed in.
      if (token != _loadToken || _userId != userId) return;
      _notifications.addAll(stored);
    });
  }

  /// Marks all notifications as read.
  Future<void> markAllRead() async {
    if (_notifications.isEmpty) return;
    final updated = _notifications
        .map((notification) => notification.copyWith(isRead: true))
        .toList();
    _notifications
      ..clear()
      ..addAll(updated);
    notifyListeners();
    await _persist();
  }

  /// Marks a specific notification as read.
  Future<void> markRead(String id) async {
    final index = _notifications.indexWhere(
      (notification) => notification.id == id,
    );
    if (index == -1 || _notifications[index].isRead) return;
    _notifications[index] = _notifications[index].copyWith(isRead: true);
    notifyListeners();
    await _persist();
  }

  /// Clears all notifications of the current user.
  Future<void> clear() async {
    if (_notifications.isEmpty) return;
    _notifications.clear();
    notifyListeners();
    await _persist();
  }

  /// Merges [generated] notifications into the current user's list.
  ///
  /// Notifications are de-duplicated by [NotificationModel.id], so calling this
  /// repeatedly never creates duplicates. Read state of existing notifications
  /// is preserved because already-known ids are skipped.
  Future<void> mergeGenerated(List<NotificationModel> generated) async {
    if (generated.isEmpty || _userId == null) return;
    final known = {for (final n in _notifications) n.id};
    var changed = false;
    for (final n in generated) {
      if (known.add(n.id)) {
        _notifications.add(n);
        changed = true;
      }
    }
    if (!changed) return;
    _notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
    await _persist();
  }

  /// Saves the current list under the signed-in user's key.
  Future<void> _persist() async {
    final id = _userId;
    if (id == null) return;
    await _repository.save(id, _notifications);
  }

  @override
  void reset() {
    // Drop the previous account's inbox before the next login.
    _loadToken++;
    _userId = null;
    _notifications.clear();
    super.reset();
  }
}
