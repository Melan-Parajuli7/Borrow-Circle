import '../../data/models/item_model.dart';
import '../../data/repositories/item_repository.dart';
import '../../data/services/offline_cache_service.dart';
import 'base_viewmodel.dart';

/// ViewModel for item management (feed, search, my listings, CRUD).
///
/// Holds the item feed, the user's own listings, and active filters.
/// Delegates all data operations to the [ItemRepository].
class ItemViewModel extends BaseViewModel {
  /// Creates an [ItemViewModel] backed by [repository].
  ItemViewModel(this._repository, [this._cache]);

  /// Repository used to perform item CRUD and feed operations.
  final ItemRepository _repository;
  final OfflineCacheService? _cache;

  bool _isOffline = false;

  /// True when showing locally cached items after a network failure.
  bool get isOffline => _isOffline;

  // Feed state
  final List<ItemModel> _items = [];

  /// The full list of items for the current feed.
  List<ItemModel> get items => _items;

  bool _hasMore = false;

  /// Whether more pages of the feed are available.
  bool get hasMore => _hasMore;

  int _page = 1;

  // Filters
  String _search = '';

  /// Current search query.
  String get search => _search;

  String? _category;

  /// Currently selected category filter, if any.
  String? get category => _category;

  String? _condition;

  /// Currently selected condition filter, if any.
  String? get condition => _condition;

  bool _onlyAvailable = false;

  /// Whether only available items are shown.
  bool get onlyAvailable => _onlyAvailable;

  double? _minPrice;
  double? get minPrice => _minPrice;

  double? _maxPrice;
  double? get maxPrice => _maxPrice;

  String? _pickupZone;
  String? get pickupZone => _pickupZone;

  bool _onlyExamEssential = false;
  bool get onlyExamEssential => _onlyExamEssential;

  String? _availableFrom;
  String? get availableFrom => _availableFrom;

  String? _availableTo;
  String? get availableTo => _availableTo;

  String _sortBy = 'newest'; // 'newest' | 'most_borrowed' | 'price_asc' | 'price_desc'
  String get sortBy => _sortBy;

  String _typeFilter = 'all'; // 'all' | 'peer' | 'group'
  /// Current type filter: 'all', 'peer', or 'group'.
  String get typeFilter => _typeFilter;

  /// Items matching the current type filter.
  List<ItemModel> get visibleItems {
    if (_typeFilter == 'peer')
      return _items.where((i) => !i.isGroupItem).toList();
    if (_typeFilter == 'group')
      return _items.where((i) => i.isGroupItem).toList();
    return _items;
  }

  /// Whether any filters (category, condition, availability, price, zone, dates, exam) are active.
  bool get hasActiveFilters =>
      _category != null ||
      _condition != null ||
      _onlyAvailable ||
      _minPrice != null ||
      _maxPrice != null ||
      _pickupZone != null ||
      _onlyExamEssential ||
      _availableFrom != null ||
      _availableTo != null;

  // My listings state
  final List<ItemModel> _myItems = [];

  /// The current user's own item listings.
  List<ItemModel> get myItems => _myItems;

  int _myTotal = 0;

  /// Total number of the user's own listings.
  int get myTotal => _myTotal;

  // Action state
  bool _isSaving = false;

  /// Whether a save (create/update) operation is in progress.
  bool get isSaving => _isSaving;

  String? _actionError;

  /// Error from the last item action, if any.
  String? get actionError => _actionError;

  /// Loads the item feed (first page), falling back to offline cache on error.
  Future<void> load() async {
    setBusy(true);
    clearError();
    try {
      _page = 1;
      final result = await _repository.getItems(
        search: _search,
        category: _category,
        condition: _condition,
        available: _onlyAvailable ? true : null,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        pickupZone: _pickupZone,
        examEssential: _onlyExamEssential ? true : null,
        availableFrom: _availableFrom,
        availableTo: _availableTo,
        sort: _sortBy,
        page: 1,
        limit: 10,
      );
      _items
        ..clear()
        ..addAll(result.data);
      _hasMore = result.hasMore;
      _isOffline = false;
      if (_search.isEmpty && !hasActiveFilters && _sortBy == 'newest') {
        await _cache?.saveJsonList(
          OfflineCacheService.itemsKey,
          _items.map((e) => e.toJson()).toList(),
        );
      }
      setBusy(false);
    } catch (e) {
      final cached = _cache?.readJsonList(OfflineCacheService.itemsKey) ?? const [];
      if (cached.isNotEmpty) {
        _items
          ..clear()
          ..addAll(cached.map(ItemModel.fromJson));
        _hasMore = false;
        _isOffline = true;
        setBusy(false);
      } else {
        setError(e.toString());
      }
    }
  }

  /// Loads the next page of the feed.
  Future<void> loadMore() async {
    if (isLoading || _isSaving || !_hasMore) return;
    _isSaving = true;
    notifyListeners();
    try {
      final result = await _repository.getItems(
        search: _search,
        category: _category,
        condition: _condition,
        available: _onlyAvailable ? true : null,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        pickupZone: _pickupZone,
        examEssential: _onlyExamEssential ? true : null,
        availableFrom: _availableFrom,
        availableTo: _availableTo,
        sort: _sortBy,
        page: _page + 1,
        limit: 10,
      );
      _page++;
      _items.addAll(result.data);
      _hasMore = result.hasMore;
    } catch (_) {
      // Keep what we already have
    }
    _isSaving = false;
    notifyListeners();
  }

  /// Sets the type filter and reloads.
  void setType(String type) {
    _typeFilter = type;
    notifyListeners();
  }

  /// Changes the sort mode and reloads.
  Future<void> setSort(String sort) async {
    _sortBy = sort;
    await load();
  }

  /// Toggles exam-week essentials filter and reloads.
  Future<void> setExamEssential(bool value) async {
    _onlyExamEssential = value;
    await load();
  }

  /// Sets the search query and reloads.
  Future<void> setSearch(String text) async {
    _search = text.trim();
    await load();
  }

  /// Applies filters and reloads.
  Future<void> applyFilters({
    String? category,
    String? condition,
    required bool onlyAvailable,
    double? minPrice,
    double? maxPrice,
    String? pickupZone,
    bool onlyExamEssential = false,
    String? availableFrom,
    String? availableTo,
  }) async {
    _category = category;
    _condition = condition;
    _onlyAvailable = onlyAvailable;
    _minPrice = minPrice;
    _maxPrice = maxPrice;
    _pickupZone = pickupZone;
    _onlyExamEssential = onlyExamEssential;
    _availableFrom = availableFrom;
    _availableTo = availableTo;
    await load();
  }

  /// Loads the current user's listings.
  Future<void> loadMine() async {
    await runWithLoading(() async {
      final result = await _repository.getMyItems();
      _myItems
        ..clear()
        ..addAll(result.data);
      _myTotal = result.total;
    });
  }

  /// Creates a new item.
  ///
  /// Returns the created [ItemModel] on success, or `null` on failure.
  Future<ItemModel?> createItem({
    required String title,
    String? description,
    String? category,
    required String condition,
    required bool isGroupItem,
    String? groupName,
    String? imagePath,
    double itemValue = 0,
    double depositAmount = 0,
    double perDayCharge = 0,
    double insuranceAmount = 0,
    String insuranceType = 'per_loan',
    double minBorrowerRating = 0,
    String? pickupZone,
    bool isExamEssential = false,
  }) async {
    return runWithLoadingValue(() async {
      return await _repository.createItem(
        title: title,
        description: description,
        category: category,
        condition: condition,
        isGroupItem: isGroupItem,
        groupName: groupName,
        imagePath: imagePath,
        itemValue: itemValue,
        depositAmount: depositAmount,
        perDayCharge: perDayCharge,
        insuranceAmount: insuranceAmount,
        insuranceType: insuranceType,
        minBorrowerRating: minBorrowerRating,
        pickupZone: pickupZone,
        isExamEssential: isExamEssential,
      );
    });
  }

  /// Updates an existing item.
  ///
  /// Returns the updated [ItemModel] on success, or `null` on failure.
  Future<ItemModel?> updateItem(
    int id, {
    required String title,
    String? description,
    String? category,
    required String condition,
    required bool isGroupItem,
    String? groupName,
    bool? isAvailable,
    String? imagePath,
    double itemValue = 0,
    double depositAmount = 0,
    double perDayCharge = 0,
    double insuranceAmount = 0,
    String insuranceType = 'per_loan',
    double minBorrowerRating = 0,
    String? pickupZone,
    bool isExamEssential = false,
  }) async {
    return runWithLoadingValue(() async {
      return await _repository.updateItem(
        id,
        title: title,
        description: description,
        category: category,
        condition: condition,
        isGroupItem: isGroupItem,
        groupName: groupName,
        isAvailable: isAvailable,
        imagePath: imagePath,
        itemValue: itemValue,
        depositAmount: depositAmount,
        perDayCharge: perDayCharge,
        insuranceAmount: insuranceAmount,
        insuranceType: insuranceType,
        minBorrowerRating: minBorrowerRating,
        pickupZone: pickupZone,
        isExamEssential: isExamEssential,
      );
    });
  }

  /// Deletes an item.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> deleteItem(int id) async {
    return runWithLoading(() async {
      await _repository.deleteItem(id);
    });
  }

  /// Fetches a single item by ID.
  ///
  /// Returns the [ItemModel] on success, or `null` on failure.
  Future<ItemModel?> getItem(int id) async {
    return runWithLoadingValue(() async {
      return await _repository.getItem(id);
    });
  }

  @override
  void reset() {
    super.reset();
    _items.clear();
    _myItems.clear();
    _myTotal = 0;
    _search = '';
    _category = null;
    _condition = null;
    _onlyAvailable = false;
    _minPrice = null;
    _maxPrice = null;
    _pickupZone = null;
    _onlyExamEssential = false;
    _availableFrom = null;
    _availableTo = null;
    _sortBy = 'newest';
    _typeFilter = 'all';
    _isOffline = false;
    _hasMore = false;
    _page = 1;
    _isSaving = false;
    _actionError = null;
  }
}
