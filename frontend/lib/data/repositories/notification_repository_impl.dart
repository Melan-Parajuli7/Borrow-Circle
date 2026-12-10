import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/notification_model.dart';
import 'notification_repository.dart';

/// Concrete implementation of [NotificationRepository] using local storage.
///
/// Each account gets its own key (`borrowcircle_notifications_<userId>`), so
/// signing out and signing in as someone else starts from a clean inbox.
/// Backend notification APIs can replace this implementation later.
class NotificationRepositoryImpl implements NotificationRepository {
  static const String _keyPrefix = 'borrowcircle_notifications_';

  /// Older builds kept every account's notifications in one shared list. It is
  /// removed on the first read so those rows cannot leak into a new session.
  static const String _legacyKey = 'borrowcircle_notifications';

  String _keyFor(int userId) => '$_keyPrefix$userId';

  @override
  Future<List<NotificationModel>> load(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyKey);

    final raw = prefs.getStringList(_keyFor(userId)) ?? const [];
    return raw
        .map(
          (item) => NotificationModel.fromJson(
            jsonDecode(item) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  @override
  Future<void> save(int userId, List<NotificationModel> notifications) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _keyFor(userId),
      notifications.map((item) => jsonEncode(item.toJson())).toList(),
    );
  }
}
