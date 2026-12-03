import '../../data/models/admin_request.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin requests screen.
///
/// Holds the request list, pagination, and the status/search filters. Also
/// carries the approve / reject admin overrides. Mirrors the
/// `usePagination` behaviour.
class AdminRequestsViewModel extends BaseViewModel {
  /// Creates an [AdminRequestsViewModel] backed by [repository].
  AdminRequestsViewModel(this._repository);

  /// Repository used to perform request management.
  final AdminRepository _repository;

  final List<AdminRequest> _requests = [];

  /// The requests for the current page and filters.
  List<AdminRequest> get requests => _requests;

  int _total = 0;

  /// Total number of requests matching the filters.
  int get total => _total;

  int _page = 1;

  /// Current page (1-based).
  int get page => _page;

  int _limit = 20;

  /// Requests per page.
  int get limit => _limit;

  /// Whether another page of results is available.
  bool get hasMore => _page * _limit < _total;

  String? _status;

  /// Currently selected status filter, if any.
  String? get status => _status;

  String _search = '';

  /// Current search query (item title or requester).
  String get search => _search;

  /// Whether any filter is active.
  bool get hasActiveFilters => _status != null || _search.isNotEmpty;

  /// Loads the first page of requests.
  Future<void> load() async => goToPage(1);

  /// Loads a specific 1-based [page] of requests, replacing the current rows.
  Future<void> goToPage(int page) async {
    final target = page < 1 ? 1 : page;
    await runWithLoading(() async {
      final result = await _repository.getRequests(
        status: _status,
        search: _search.isEmpty ? null : _search,
        page: target,
        limit: _limit,
      );
      _page = target;
      _requests
        ..clear()
        ..addAll(result.data);
      _total = result.total;
    });
  }

  /// Loads the next page of requests.
  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getRequests(
        status: _status,
        search: _search.isEmpty ? null : _search,
        page: _page + 1,
        limit: _limit,
      );
      _page++;
      _requests.addAll(result.data);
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

  /// Sets the status filter and reloads from page 1.
  Future<void> setStatus(String? status) async {
    _status = status;
    await load();
  }

  /// Sets the search query and reloads from page 1.
  Future<void> setSearch(String text) async {
    _search = text.trim();
    await load();
  }

  /// The request opened from the list, if any.
  AdminRequest? _selected;

  /// The request opened from the list, if any.
  AdminRequest? get selectedRequest => _selected;

  /// Loads a single request by ID for the detail screen.
  ///
  /// Returns `true` on success, `false` on failure (error captured via
  /// [BaseViewModel.setError]).
  Future<bool> loadRequest(int id) async {
    return (await runWithLoadingValue(() async {
      final request = await _repository.getRequest(id);
      _selected = request;
      return request;
    })) != null;
  }

  /// Approves [requestId] (admin override) and refreshes the list.
  ///
  /// Returns the updated request on success, or `null` on failure.
  Future<AdminRequest?> approve(int requestId) async {
    return runWithLoadingValue(() async {
      final updated = await _repository.approveRequest(requestId);
      final index = _requests.indexWhere((r) => r.id == requestId);
      if (index != -1) _requests[index] = updated;
      if (_selected?.id == requestId) _selected = updated;
      return updated;
    });
  }

  /// Rejects [requestId] and refreshes the list.
  ///
  /// Returns the updated request on success, or `null` on failure.
  Future<AdminRequest?> reject(int requestId) async {
    return runWithLoadingValue(() async {
      final updated = await _repository.rejectRequest(requestId);
      final index = _requests.indexWhere((r) => r.id == requestId);
      if (index != -1) _requests[index] = updated;
      if (_selected?.id == requestId) _selected = updated;
      return updated;
    });
  }

  @override
  void reset() {
    super.reset();
    _requests.clear();
    _total = 0;
    _page = 1;
    _status = null;
    _search = '';
    _selected = null;
    _isBusyMore = false;
  }
}
