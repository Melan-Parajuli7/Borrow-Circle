import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight offline JSON cache over [SharedPreferences].
///
/// Keeps the most recent feed items, loans, and profile available so campus
/// Wi-Fi drops never leave key screens empty.
class OfflineCacheService {
  OfflineCacheService(this._prefs);

  final SharedPreferences _prefs;

  static const String itemsKey = 'cache_items_feed_v1';
  static const String borrowingLoansKey = 'cache_loans_borrowing_v1';
  static const String lendingLoansKey = 'cache_loans_lending_v1';

  Future<void> saveJsonList(
    String key,
    List<Map<String, dynamic>> list,
  ) async {
    try {
      await _prefs.setString(key, jsonEncode(list));
    } catch (_) {
      // Cache writes are best-effort and never block the UI.
    }
  }

  List<Map<String, dynamic>> readJsonList(String key) {
    try {
      final raw = _prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
