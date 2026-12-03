import '../../data/models/admin_loan.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin loans screen.
///
/// Holds the loan list, pagination, and the status/stage/search filters.
/// Mirrors the `usePagination` behaviour.
class AdminLoansViewModel extends BaseViewModel {
  /// Creates an [AdminLoansViewModel] backed by [repository].
  AdminLoansViewModel(this._repository);

  /// Repository used to read loans.
  final AdminRepository _repository;

  final List<AdminLoan> _loans = [];

  /// The loans for the current page and filters.
  List<AdminLoan> get loans => _loans;

  int _total = 0;

  /// Total number of loans matching the filters.
  int get total => _total;

  int _page = 1;

  /// Current page (1-based).
  int get page => _page;

  int _limit = 20;

  /// Loans per page.
  int get limit => _limit;

  /// Whether another page of results is available.
  bool get hasMore => _page * _limit < _total;

  String? _status;

  /// Currently selected status filter, if any.
  String? get status => _status;

  String? _stage;

  /// Currently selected stage filter, if any.
  String? get stage => _stage;

  String _search = '';

  /// Current search query (item title or borrower/owner name).
  String get search => _search;

  /// The loan opened from the list, if any.
  AdminLoan? _selected;

  /// The loan opened from the list, if any.
  AdminLoan? get selectedLoan => _selected;

  /// Loads a single loan by ID for the detail screen.
  ///
  /// Returns `true` on success, `false` on failure (error captured via
  /// [BaseViewModel.setError]).
  Future<bool> loadLoan(int id) async {
    return (await runWithLoadingValue(() async {
      final loan = await _repository.getLoan(id);
      _selected = loan;
      return loan;
    })) != null;
  }

  /// Whether any filter is active.
  bool get hasActiveFilters => _status != null || _stage != null || _search.isNotEmpty;

  /// Loads the first page of loans.
  Future<void> load() async => goToPage(1);

  /// Loads a specific 1-based [page] of loans, replacing the current rows.
  Future<void> goToPage(int page) async {
    final target = page < 1 ? 1 : page;
    await runWithLoading(() async {
      final result = await _repository.getLoans(
        status: _status,
        stage: _stage,
        search: _search.isEmpty ? null : _search,
        page: target,
        limit: _limit,
      );
      _page = target;
      _loans
        ..clear()
        ..addAll(result.data);
      _total = result.total;
    });
  }

  /// Loads the next page of loans.
  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getLoans(
        status: _status,
        stage: _stage,
        search: _search.isEmpty ? null : _search,
        page: _page + 1,
        limit: _limit,
      );
      _page++;
      _loans.addAll(result.data);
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

  /// Sets filters and reloads from page 1.
  Future<void> applyFilters({
    String? status,
    String? stage,
    String? search,
  }) async {
    _status = status;
    _stage = stage;
    _search = (search ?? '').trim();
    await load();
  }

  /// Clears all filters and reloads.
  Future<void> clearFilters() async {
    _status = null;
    _stage = null;
    _search = '';
    await load();
  }

  @override
  void reset() {
    super.reset();
    _loans.clear();
    _total = 0;
    _page = 1;
    _status = null;
    _stage = null;
    _search = '';
    _selected = null;
    _isBusyMore = false;
  }
}
