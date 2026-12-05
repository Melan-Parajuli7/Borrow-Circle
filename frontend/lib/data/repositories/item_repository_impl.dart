import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../data/models/item_model.dart';
import '../../data/models/paged.dart';
import 'item_repository.dart';

/// Concrete implementation of [ItemRepository] backed by the Express API.
class ItemRepositoryImpl implements ItemRepository {
  /// API client used to make authenticated HTTP requests.
  final ApiClient _apiClient;

  /// Creates an [ItemRepositoryImpl] with the given [apiClient].
  ItemRepositoryImpl(this._apiClient);

  @override
  Future<Paged<ItemModel>> getItems({
    String? search,
    String? category,
    String? condition,
    bool? available,
    double? minPrice,
    double? maxPrice,
    String? pickupZone,
    bool? examEssential,
    bool? featured,
    String? availableFrom,
    String? availableTo,
    String? sort,
    int page = 1,
    int limit = 10,
  }) async {
    final json = await _apiClient.get(
      AppConstants.itemsEndpoint,
      query: {
        'search': search,
        'category': category,
        'condition': condition,
        'available': available,
        if (minPrice != null) 'min_price': minPrice,
        if (maxPrice != null) 'max_price': maxPrice,
        if (pickupZone != null) 'pickup_zone': pickupZone,
        if (examEssential != null) 'exam_essential': examEssential,
        if (featured != null) 'featured': featured,
        if (availableFrom != null) 'available_from': availableFrom,
        if (availableTo != null) 'available_to': availableTo,
        if (sort != null) 'sort': sort,
        'page': page,
        'limit': limit,
      },
    );
    return Paged<ItemModel>.fromJson(json, 'items', ItemModel.fromJson);
  }

  @override
  Future<Paged<ItemModel>> getMyItems({int page = 1, int limit = 50}) async {
    final json = await _apiClient.get(
      AppConstants.myItemsEndpoint,
      query: {'page': page, 'limit': limit},
    );
    return Paged<ItemModel>.fromJson(json, 'items', ItemModel.fromJson);
  }

  @override
  Future<ItemModel> getItem(int id) async {
    final json = await _apiClient.get('${AppConstants.itemsEndpoint}/$id');
    return ItemModel.fromJson(json['item']);
  }

  @override
  Future<ItemModel> createItem({
    required String title,
    String? description,
    String? category,
    String condition = 'good',
    bool isGroupItem = false,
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
    final json = await _apiClient.multipart(
      'POST',
      AppConstants.itemsEndpoint,
      fields: _fields(
        title,
        description,
        category,
        condition,
        isGroupItem,
        groupName,
        itemValue: itemValue,
        depositAmount: depositAmount,
        perDayCharge: perDayCharge,
        insuranceAmount: insuranceAmount,
        insuranceType: insuranceType,
        minBorrowerRating: minBorrowerRating,
        pickupZone: pickupZone,
        isExamEssential: isExamEssential,
      ),
      fileField: 'image',
      filePath: imagePath,
    );
    return ItemModel.fromJson(json['item']);
  }

  @override
  Future<ItemModel> updateItem(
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
    final fields = _fields(
      title,
      description,
      category,
      condition,
      isGroupItem,
      groupName,
      itemValue: itemValue,
      depositAmount: depositAmount,
      perDayCharge: perDayCharge,
      insuranceAmount: insuranceAmount,
      insuranceType: insuranceType,
      minBorrowerRating: minBorrowerRating,
      pickupZone: pickupZone,
      isExamEssential: isExamEssential,
    );
    if (isAvailable != null) fields['is_available'] = '$isAvailable';
    final json = await _apiClient.multipart(
      'PUT',
      '${AppConstants.itemsEndpoint}/$id',
      fields: fields,
      fileField: 'image',
      filePath: imagePath,
    );
    return ItemModel.fromJson(json['item']);
  }

  @override
  Future<void> deleteItem(int id) async {
    await _apiClient.delete('${AppConstants.itemsEndpoint}/$id');
  }

  Map<String, String> _fields(
    String title,
    String? description,
    String? category,
    String condition,
    bool isGroupItem,
    String? groupName, {
    double itemValue = 0,
    double depositAmount = 0,
    double perDayCharge = 0,
    double insuranceAmount = 0,
    String insuranceType = 'per_loan',
    double minBorrowerRating = 0,
    String? pickupZone,
    bool isExamEssential = false,
  }) {
    return {
      'title': title.trim(),
      'description': (description ?? '').trim(),
      'category': (category ?? '').trim(),
      'condition': condition,
      'is_group_item': '$isGroupItem',
      'group_name': isGroupItem ? (groupName ?? '').trim() : '',
      // The prices the lister set, as plain numbers (multipart sends strings).
      'item_value': _price(itemValue),
      'deposit_amount': _price(depositAmount),
      'per_day_charge': _price(perDayCharge),
      'insurance_amount': _price(insuranceAmount),
      'insurance_type': insuranceType.trim().isEmpty
          ? 'per_loan'
          : insuranceType.trim(),
      'min_borrower_rating': _price(minBorrowerRating),
      if (pickupZone != null && pickupZone.trim().isNotEmpty)
        'pickup_zone': pickupZone.trim(),
      'is_exam_essential': '$isExamEssential',
    };
  }

  /// Formats a price the way the backend parses it (DECIMAL(10,2)).
  String _price(double amount) {
    final rounded = (amount.isFinite ? amount : 0) * 100;
    final value = rounded.round() / 100;
    return value == value.truncate()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
  }
}
