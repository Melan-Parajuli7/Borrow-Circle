import '../../data/models/admin_item.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin items screen.
///
/// Holds the listing list, pagination, and the search/category/condition/
/// availability filters. Mirrors the `usePagination` behaviour.
class AdminItemsViewModel extends BaseViewModel {
  /// Creates an [AdminItemsViewModel] backed by [repository].
  AdminItemsViewModel(this._repository);

  /// Repository used to perform item management.
  final AdminRepository _repository;

  final List<AdminItem> _items = [];

  /// The listings for the current page and filters.
  List<AdminItem> get items => _items;

  int _total = 0;

  /// Total number of listings matching the filters.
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

  /// Current search query (title).
  String get search => _search;

  String? _category;

  /// Currently selected category filter, if any.
  String? get category => _category;

  String? _condition;

  /// Currently selected condition filter, if any.
  String? get condition => _condition;

  bool? _available;

  /// Whether only available (or only unavailable) listings are shown.
  bool? get available => _available;

  int? _ownerId;

  /// Owner filter, if any.
  int? get ownerId => _ownerId;

  /// Whether any filter is active.
  bool get hasActiveFilters =>
      _search.isNotEmpty ||
      _category != null ||
      _condition != null ||
      _available != null ||
      _ownerId != null;

  /// Loads the first page of listings.
  Future<void> load() async => goToPage(1);

  /// Loads a specific 1-based [page] of listings, replacing the current rows.
  Future<void> goToPage(int page) async {
    final target = page < 1 ? 1 : page;
    await runWithLoading(() async {
      final result = await _repository.getItems(
        search: _search.isEmpty ? null : _search,
        category: _category,
        condition: _condition,
        available: _available,
        ownerId: _ownerId,
        page: target,
        limit: _limit,
      );
      _page = target;
      _items
        ..clear()
        ..addAll(result.data);
      _total = result.total;
    });
  }

  /// Loads the next page of listings.
  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getItems(
        search: _search.isEmpty ? null : _search,
        category: _category,
        condition: _condition,
        available: _available,
        ownerId: _ownerId,
        page: _page + 1,
        limit: _limit,
      );
      _page++;
      _items.addAll(result.data);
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

  /// Applies filters and reloads from page 1.
  Future<void> applyFilters({
    String? category,
    String? condition,
    bool? available,
    int? ownerId,
  }) async {
    _category = category;
    _condition = condition;
    _available = available;
    _ownerId = ownerId;
    await load();
  }

  /// The listing opened from the list, if any.
  AdminItem? _selected;

  /// The listing opened from the list, if any.
  AdminItem? get selectedItem => _selected;

  /// Loads a single listing by ID for the detail screen.
  ///
  /// Returns `true` on success, `false` on failure (error captured via
  /// [BaseViewModel.setError]).
  Future<bool> loadItem(int id) async {
    return (await runWithLoadingValue(() async {
      final item = await _repository.getItem(id);
      _selected = item;
      return item;
    })) != null;
  }

  /// Clears all filters and reloads.
  Future<void> clearFilters() async {
    _category = null;
    _condition = null;
    _available = null;
    _ownerId = null;
    _search = '';
    await load();
  }

  /// Deletes [id] and refreshes the list.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> removeItem(int id) async {
    return runWithLoading(() async {
      await _repository.deleteItem(id);
      _items.removeWhere((i) => i.id == id);
      _total = (_total - 1).clamp(0, _total);
    });
  }

  @override
  void reset() {
    super.reset();
    _items.clear();
    _total = 0;
    _page = 1;
    _search = '';
    _category = null;
    _condition = null;
    _available = null;
    _ownerId = null;
    _selected = null;
    _isBusyMore = false;
  }
}
