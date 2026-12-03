import '../../data/models/admin_review.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin reviews screen.
///
/// Holds the review list, pagination, and the rating/search filters. Also
/// carries the delete moderation action. Mirrors the `usePagination`
/// behaviour.
class AdminReviewsViewModel extends BaseViewModel {
  /// Creates an [AdminReviewsViewModel] backed by [repository].
  AdminReviewsViewModel(this._repository);

  /// Repository used to perform review moderation.
  final AdminRepository _repository;

  final List<AdminReview> _reviews = [];

  /// The reviews for the current page and filters.
  List<AdminReview> get reviews => _reviews;

  int _total = 0;

  /// Total number of reviews matching the filters.
  int get total => _total;

  int _page = 1;

  /// Current page (1-based).
  int get page => _page;

  int _limit = 20;

  /// Reviews per page.
  int get limit => _limit;

  /// Whether another page of results is available.
  bool get hasMore => _page * _limit < _total;

  int? _rating;

  /// Currently selected rating filter, if any.
  int? get rating => _rating;

  String _search = '';

  /// Current search query (item title or reviewer/reviewee name).
  String get search => _search;

  /// Whether any filter is active.
  bool get hasActiveFilters => _rating != null || _search.isNotEmpty;

  /// Loads the first page of reviews.
  Future<void> load() async => goToPage(1);

  /// Loads a specific 1-based [page] of reviews, replacing the current rows.
  Future<void> goToPage(int page) async {
    final target = page < 1 ? 1 : page;
    await runWithLoading(() async {
      final result = await _repository.getReviews(
        rating: _rating,
        search: _search.isEmpty ? null : _search,
        page: target,
        limit: _limit,
      );
      _page = target;
      _reviews
        ..clear()
        ..addAll(result.data);
      _total = result.total;
    });
  }

  /// Loads the next page of reviews.
  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getReviews(
        rating: _rating,
        search: _search.isEmpty ? null : _search,
        page: _page + 1,
        limit: _limit,
      );
      _page++;
      _reviews.addAll(result.data);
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

  /// Sets the rating filter and reloads from page 1.
  Future<void> setRating(int? rating) async {
    _rating = rating;
    await load();
  }

  /// Sets the search query and reloads from page 1.
  Future<void> setSearch(String text) async {
    _search = text.trim();
    await load();
  }

  /// The review opened from the list, if any.
  AdminReview? _selected;

  /// The review opened from the list, if any.
  AdminReview? get selectedReview => _selected;

  /// Loads a single review by ID for the detail screen.
  ///
  /// Returns `true` on success, `false` on failure (error captured via
  /// [BaseViewModel.setError]).
  Future<bool> loadReview(int id) async {
    return (await runWithLoadingValue(() async {
      final review = await _repository.getReview(id);
      _selected = review;
      return review;
    })) != null;
  }

  /// Deletes [reviewId] for moderation and refreshes the list.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> removeReview(int reviewId) async {
    return runWithLoading(() async {
      await _repository.deleteReview(reviewId);
      _reviews.removeWhere((r) => r.id == reviewId);
      _total = (_total - 1).clamp(0, _total);
    });
  }

  @override
  void reset() {
    super.reset();
    _reviews.clear();
    _total = 0;
    _page = 1;
    _rating = null;
    _search = '';
    _selected = null;
    _isBusyMore = false;
  }
}
