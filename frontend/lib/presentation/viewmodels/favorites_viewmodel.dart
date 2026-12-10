import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'base_viewmodel.dart';

/// Per-user local storage for bookmarked / saved items.
class FavoritesViewModel extends BaseViewModel {
  static const _prefix = 'favorites_';

  final Set<int> _favoriteIds = {};
  int? _userId;
  int _loadToken = 0;

  /// IDs of items saved by the currently signed-in user.
  Set<int> get favoriteIds => Set.unmodifiable(_favoriteIds);

  /// Total number of saved items.
  int get count => _favoriteIds.length;

  /// Whether [itemId] is currently saved.
  bool isFavorite(int itemId) => _favoriteIds.contains(itemId);

  /// Loads saved item IDs for [userId].
  Future<void> load(int userId) async {
    final token = ++_loadToken;
    _userId = userId;
    _favoriteIds.clear();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    if (token != _loadToken || _userId != userId) return;
    final raw = prefs.getString('$_prefix$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _favoriteIds.addAll(
            decoded.map((e) => (e as num?)?.toInt()).whereType<int>(),
          );
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Toggles [itemId] in the current user's saved list and returns the new
  /// saved state (`true` when added, `false` when removed).
  Future<bool> toggle(int itemId) async {
    final added = !_favoriteIds.contains(itemId);
    if (added) {
      _favoriteIds.add(itemId);
    } else {
      _favoriteIds.remove(itemId);
    }
    notifyListeners();
    await _persist();
    return added;
  }

  Future<void> _persist() async {
    final id = _userId;
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$id', jsonEncode(_favoriteIds.toList()));
  }

  @override
  void reset() {
    _loadToken++;
    _userId = null;
    _favoriteIds.clear();
    super.reset();
  }
}
