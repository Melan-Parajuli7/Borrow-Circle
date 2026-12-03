import '../../data/models/admin_user.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin users screen.
///
/// Holds the account list, pagination, and the search/role filters.
/// Mirrors the `usePagination` behaviour: load / loading / error / paginate.
class AdminUsersViewModel extends BaseViewModel {
  /// Creates an [AdminUsersViewModel] backed by [repository].
  AdminUsersViewModel(this._repository);

  /// Repository used to perform user management.
  final AdminRepository _repository;

  final List<AdminUser> _users = [];

  /// The accounts for the current page and filters.
  List<AdminUser> get users => _users;

  int _total = 0;

  /// Total number of accounts matching the filters.
  int get total => _total;

  int _page = 1;

  /// Current page (1-based).
  int get page => _page;

  int _limit = 20;

  /// Items per page.
  int get limit => _limit;

  /// Whether another page of results is available.
  bool get hasMore => _page * _limit < _total;

  String _search = '';

  /// Current search query (name or email).
  String get search => _search;

  String? _role;

  /// Currently selected role filter, if any.
  String? get role => _role;

  /// Whether any filter is active.
  bool get hasActiveFilters => _search.isNotEmpty || _role != null;

  /// Loads the first page of accounts.
  Future<void> load() async => goToPage(1);

  /// Loads a specific 1-based [page] of accounts, replacing the current rows.
  Future<void> goToPage(int page) async {
    final target = page < 1 ? 1 : page;
    await runWithLoading(() async {
      final result = await _repository.getUsers(
        search: _search.isEmpty ? null : _search,
        role: _role,
        page: target,
        limit: _limit,
      );
      _page = target;
      _users
        ..clear()
        ..addAll(result.data);
      _total = result.total;
    });
  }

  /// Loads the next page of accounts.
  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getUsers(
        search: _search.isEmpty ? null : _search,
        role: _role,
        page: _page + 1,
        limit: _limit,
      );
      _page++;
      _users.addAll(result.data);
      _total = result.total;
    } catch (_) {
      // Keep what we already have.
    }
    _isBusyMore = false;
    notifyListeners();
  }

  bool _isBusyMore = false;

  /// Whether a background page load is in progress.
  bool get isLoadingMore => _isBusyMore;

  /// Sets the search query and reloads from page 1.
  Future<void> setSearch(String text) async {
    _search = text.trim();
    await load();
  }

  /// Sets the role filter and reloads from page 1.
  Future<void> setRole(String? role) async {
    _role = role;
    await load();
  }

  /// The account opened from the list, if any.
  AdminUser? _selected;

  /// The account opened from the list, if any.
  AdminUser? get selectedUser => _selected;

  /// Loads a single account by ID for the detail screen.
  ///
  /// Returns `true` on success, `false` on failure (error captured via
  /// [BaseViewModel.setError]).
  Future<bool> loadUser(int id) async {
    return (await runWithLoadingValue(() async {
      final user = await _repository.getUser(id);
      _selected = user;
      return user;
    })) != null;
  }

  /// Changes the role of [userId] and refreshes the list.
  ///
  /// Returns `true` on success, `false` on failure (error captured via
  /// [BaseViewModel.setError]).
  Future<bool> changeRole(int userId, String role) async {
    return (await runWithLoadingValue(() async {
      final updated = await _repository.updateUserRole(userId, role);
      final index = _users.indexWhere((u) => u.id == userId);
      if (index != -1) _users[index] = updated;
      if (_selected?.id == userId) _selected = updated;
      return updated;
    })) != null;
  }

  /// Deletes [userId] and refreshes the list.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> removeUser(int userId) async {
    return runWithLoading(() async {
      await _repository.deleteUser(userId);
      _users.removeWhere((u) => u.id == userId);
      _total = (_total - 1).clamp(0, _total);
    });
  }

  @override
  void reset() {
    super.reset();
    _users.clear();
    _total = 0;
    _page = 1;
    _search = '';
    _role = null;
    _selected = null;
    _isBusyMore = false;
  }
}
