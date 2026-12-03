import 'json_helpers.dart';

/// An item listing as seen by the admin.
///
/// Returned by `GET /api/admin/items` and `GET /items/:id` (admins may read
/// any listing). Keys follow the backend's snake_case JSON.
class AdminItem {
  /// Unique identifier of the item.
  final int id;

  /// Title of the item.
  final String title;

  /// Optional description of the item.
  final String? description;

  /// Image URL path (relative to backend host), if any.
  final String? imageUrl;

  /// Category of the item (e.g. 'Study essentials', 'Electronics').
  final String? category;

  /// Condition of the item (new, like_new, good, fair, poor).
  final String condition;

  /// Owner's user ID.
  final int ownerId;

  /// Owner's display name.
  final String ownerName;

  /// Owner's avatar file name, if any.
  final String? ownerAvatar;

  /// Whether the item is currently available for borrowing.
  final bool isAvailable;

  /// Whether this is a group item.
  final bool isGroupItem;

  /// Group name (if [isGroupItem] is true).
  final String? groupName;

  /// Whether a handed-over loan still holds this item.
  final bool isOnLoan;

  /// Timestamp when the item was created.
  final DateTime? createdAt;

  /// What the item is worth.
  final double itemValue;

  /// Refundable deposit the lister set.
  final double depositAmount;

  /// Rental charge per day the lister set.
  final double perDayCharge;

  /// Insurance premium the lister set.
  final double insuranceAmount;

  /// How [insuranceAmount] is applied: per_loan / per_day / per_week.
  final String insuranceType;

  /// Creates an [AdminItem] with the given properties.
  const AdminItem({
    required this.id,
    required this.title,
    this.description,
    this.imageUrl,
    this.category,
    this.condition = 'good',
    required this.ownerId,
    required this.ownerName,
    this.ownerAvatar,
    this.isAvailable = true,
    this.isGroupItem = false,
    this.groupName,
    this.isOnLoan = false,
    this.createdAt,
    this.itemValue = 0,
    this.depositAmount = 0,
    this.perDayCharge = 0,
    this.insuranceAmount = 0,
    this.insuranceType = 'per_loan',
  });

  /// Creates an [AdminItem] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `title`, `description`, `image_url`, `category`,
  /// `condition`, `owner_id`, `owner_name`, `owner_avatar`, `is_available`,
  /// `is_group_item`, `group_name`, `is_on_loan`, `created_at`, plus the
  /// pricing fields `item_value`, `deposit_amount`, `per_day_charge`,
  /// `insurance_amount`, `insurance_type`.
  factory AdminItem.fromJson(Map<String, dynamic> j) => AdminItem(
    id: (j['id'] as num).toInt(),
    title: j['title'] as String? ?? '',
    description: j['description'] as String?,
    imageUrl: j['image_url'] as String?,
    category: j['category'] as String?,
    condition: j['condition'] as String? ?? 'good',
    ownerId: (j['owner_id'] as num).toInt(),
    ownerName: j['owner_name'] as String? ?? '',
    ownerAvatar: j['owner_avatar'] as String?,
    isAvailable: parseBool(j['is_available'], fallback: true),
    isGroupItem: parseBool(j['is_group_item']),
    groupName: j['group_name'] as String?,
    isOnLoan: parseBool(j['is_on_loan']),
    createdAt: DateTime.tryParse('${j['created_at']}'),
    itemValue: _num(j['item_value']),
    depositAmount: _num(j['deposit_amount']),
    perDayCharge: _num(j['per_day_charge']),
    insuranceAmount: _num(j['insurance_amount']),
    insuranceType: j['insurance_type'] as String? ?? 'per_loan',
  );

  /// Converts this [AdminItem] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'image_url': imageUrl,
    'category': category,
    'condition': condition,
    'owner_id': ownerId,
    'owner_name': ownerName,
    'owner_avatar': ownerAvatar,
    'is_available': isAvailable,
    'is_group_item': isGroupItem,
    'group_name': groupName,
    'is_on_loan': isOnLoan,
    'created_at': createdAt?.toIso8601String(),
    'item_value': itemValue,
    'deposit_amount': depositAmount,
    'per_day_charge': perDayCharge,
    'insurance_amount': insuranceAmount,
    'insurance_type': insuranceType,
  };

  /// Reads a DECIMAL column, which arrives as a float8 or a string.
  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  /// Returns a copy of this [AdminItem] with the given fields replaced.
  ///
  /// Any parameter left as `null` retains the existing value.
  AdminItem copyWith({
    int? id,
    String? title,
    String? description,
    String? imageUrl,
    String? category,
    String? condition,
    int? ownerId,
    String? ownerName,
    String? ownerAvatar,
    bool? isAvailable,
    bool? isGroupItem,
    String? groupName,
    bool? isOnLoan,
    DateTime? createdAt,
    double? itemValue,
    double? depositAmount,
    double? perDayCharge,
    double? insuranceAmount,
    String? insuranceType,
  }) => AdminItem(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    imageUrl: imageUrl ?? this.imageUrl,
    category: category ?? this.category,
    condition: condition ?? this.condition,
    ownerId: ownerId ?? this.ownerId,
    ownerName: ownerName ?? this.ownerName,
    ownerAvatar: ownerAvatar ?? this.ownerAvatar,
    isAvailable: isAvailable ?? this.isAvailable,
    isGroupItem: isGroupItem ?? this.isGroupItem,
    groupName: groupName ?? this.groupName,
    isOnLoan: isOnLoan ?? this.isOnLoan,
    createdAt: createdAt ?? this.createdAt,
    itemValue: itemValue ?? this.itemValue,
    depositAmount: depositAmount ?? this.depositAmount,
    perDayCharge: perDayCharge ?? this.perDayCharge,
    insuranceAmount: insuranceAmount ?? this.insuranceAmount,
    insuranceType: insuranceType ?? this.insuranceType,
  );
}
