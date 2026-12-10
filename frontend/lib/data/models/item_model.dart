/// Public summary of the loan that currently has an item out.
///
/// It only carries the dates and the borrower's display name so the item page
/// can show when the item comes back. Payment details stay on the loan itself.
class ItemLoanInfo {
  /// Loan ID.
  final int id;

  /// First day of the loan (YYYY-MM-DD).
  final String startDate;

  /// Day the item is due back (YYYY-MM-DD).
  final String endDate;

  /// `on_loan` or `overdue`.
  final String stage;

  /// Display name of the borrower, if the API returned one.
  final String borrowerName;

  /// Creates an [ItemLoanInfo] with the given properties.
  const ItemLoanInfo({
    required this.id,
    required this.startDate,
    required this.endDate,
    this.stage = 'on_loan',
    this.borrowerName = '',
  });

  /// Creates an [ItemLoanInfo] from a JSON map.
  factory ItemLoanInfo.fromJson(Map<String, dynamic> j) => ItemLoanInfo(
    id: (j['id'] as num?)?.toInt() ?? 0,
    startDate: j['start_date'] as String? ?? '',
    endDate: j['end_date'] as String? ?? '',
    stage: j['stage'] as String? ?? 'on_loan',
    borrowerName: j['borrower_name'] as String? ?? '',
  );

  /// Converts this [ItemLoanInfo] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'start_date': startDate,
    'end_date': endDate,
    'stage': stage,
    'borrower_name': borrowerName,
  };
}

/// What a borrower pays for one loan of an item.
///
/// The numbers mirror the backend `calculateLoanCharges` helper in
/// loan.services.js exactly: a price the lister left at 0 falls back to the
/// legacy rate (deposit = 20% of the item value, insurance = 5% per week).
class PricingEstimate {
  /// Days the loan covers (both ends included).
  final int days;

  /// Refundable deposit the borrower pays up front.
  final double depositAmount;

  /// Rental charge: per-day charge x [days].
  final double rentalTotal;

  /// Insurance premium for this loan.
  final double insuranceAmount;

  /// Deposit + rental + insurance, i.e. everything due before the handover.
  final double totalAmount;

  /// How the insurance amount was applied (`per_loan`, `per_day`, `per_week`).
  final String insuranceBasis;

  /// Whether the borrower still owes something before the handover.
  bool get hasCharges =>
      depositAmount > 0 || rentalTotal > 0 || insuranceAmount > 0;

  /// Creates an estimate for [days] days of borrowing.
  const PricingEstimate({
    required this.days,
    required this.depositAmount,
    required this.rentalTotal,
    required this.insuranceAmount,
    required this.totalAmount,
    this.insuranceBasis = 'per_loan',
  });

  /// Two-decimal rounding, matching the backend `round2`.
  static double _round2(double n) =>
      (n * 100).roundToDouble() / 100;
}

/// Item model representing a borrowable item in the BorrowCircle application.
///
/// Contains item details, ownership information, and availability status.
class ItemModel {
  /// Unique identifier of the item.
  final int id;

  /// Title of the item.
  final String title;

  /// Optional description of the item.
  final String? description;

  /// Image URL path (relative to backend host), if any.
  final String? imageUrl;

  /// Category of the item (e.g., 'Study essentials', 'Electronics').
  final String? category;

  /// Condition of the item (new, like_new, good, fair, poor).
  final String condition;

  /// Owner's user ID.
  final int ownerId;

  /// Whether this is a group item.
  final bool isGroupItem;

  /// Group name (if [isGroupItem] is true).
  final String? groupName;

  /// Whether the item is currently available for borrowing.
  final bool isAvailable;

  /// Whether a handed-over loan still holds this item.
  ///
  /// This is different from `!isAvailable`: an owner can hide a listing
  /// manually, which makes it unavailable without putting it on loan.
  final bool isOnLoan;

  /// Owner's display name.
  final String ownerName;

  /// Owner's avatar file name, if any.
  final String? ownerAvatar;

  /// Timestamp when the item was created.
  final DateTime? createdAt;

  /// The loan currently holding this item, if it is on loan.
  ///
  /// Only the single-item endpoint (`GET /items/:id`) fills this in, because
  /// the feed does not need the dates of every loan.
  final ItemLoanInfo? activeLoan;

  /// What the item is worth. Legacy only — the app no longer asks for it, so
  /// new listings send 0 (which disables the old percentage fallbacks).
  final double itemValue;

  /// Refundable deposit the lister set (0 falls back to 20% of [itemValue]).
  final double depositAmount;

  /// Rental charge per day the lister set (0 = free to rent).
  final double perDayCharge;

  /// Insurance premium the lister set (0 falls back to the legacy weekly rate).
  /// New listings always store it as a one-time (`per_loan`) charge.
  final double insuranceAmount;

  /// How [insuranceAmount] is applied: per_loan / per_day / per_week.
  /// The app only ever writes `per_loan`; the other values exist so loans made
  /// by older listings keep their original maths.
  final String insuranceType;

  /// Optional minimum borrower rating (0 = open to all).
  final double minBorrowerRating;

  /// Optional campus pickup spot/zone name.
  final String? pickupZone;

  /// Whether tagged as useful during exams.
  final bool isExamEssential;

  /// Whether sponsored/featured.
  final bool isFeatured;

  /// Optional partner/sponsored label.
  final String? sponsorLabel;

  /// Total number of loans recorded for this item.
  final int borrowCount;

  /// Whether the owner's student ID has been verified.
  final bool ownerVerified;

  /// Creates an [ItemModel] with the given properties.
  const ItemModel({
    required this.id,
    required this.title,
    this.description,
    this.imageUrl,
    this.category,
    this.condition = 'good',
    required this.ownerId,
    this.isGroupItem = false,
    this.groupName,
    this.isAvailable = true,
    this.isOnLoan = false,
    this.ownerName = '',
    this.ownerAvatar,
    this.createdAt,
    this.activeLoan,
    this.itemValue = 0,
    this.depositAmount = 0,
    this.perDayCharge = 0,
    this.insuranceAmount = 0,
    this.insuranceType = 'per_loan',
    this.minBorrowerRating = 0,
    this.pickupZone,
    this.isExamEssential = false,
    this.isFeatured = false,
    this.sponsorLabel,
    this.borrowCount = 0,
    this.ownerVerified = false,
  });

  /// Whether the lister charges nothing at all (only legacy-rate fallbacks
  /// stay hidden until the loan is approved, but the listing reads as free).
  bool get isFree =>
      itemValue <= 0 && depositAmount <= 0 && perDayCharge <= 0 && insuranceAmount <= 0;

  /// Works out what a borrower pays for a [days]-day loan of this item.
  ///
  /// Same rules as the backend: a charge left at 0 falls back to the legacy
  /// rate (deposit = 20% of the item value, insurance = 5% per week).
  PricingEstimate estimateCharges(int days) {
    final duration = days < 1 ? 1 : days;
    final weeksCount = (duration / 7).ceil();

    final value = itemValue < 0 ? 0 : PricingEstimate._round2(itemValue);
    final deposit = depositAmount > 0
        ? PricingEstimate._round2(depositAmount)
        : PricingEstimate._round2(value * 0.20);
    final rental = PricingEstimate._round2(perDayCharge * duration);

    double insurance;
    final basis = insuranceType.isEmpty ? 'per_loan' : insuranceType;
    if (insuranceAmount > 0) {
      if (basis == 'per_day') {
        insurance = PricingEstimate._round2(insuranceAmount * duration);
      } else if (basis == 'per_week') {
        insurance = PricingEstimate._round2(insuranceAmount * weeksCount);
      } else {
        insurance = PricingEstimate._round2(insuranceAmount);
      }
    } else {
      // Legacy fallback: 5% of the value per week, rounded up to whole weeks.
      insurance = PricingEstimate._round2(value * 0.05 * weeksCount);
    }

    return PricingEstimate(
      days: duration,
      depositAmount: deposit,
      rentalTotal: rental,
      insuranceAmount: insurance,
      totalAmount:
          PricingEstimate._round2(deposit + rental + insurance),
      insuranceBasis: basis,
    );
  }

  /// Creates an [ItemModel] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `title`, `description`, `image_url`, `category`,
  /// `condition`, `owner_id`, `is_group_item`, `group_name`, `is_available`,
  /// `owner_name`, `owner_avatar`, `created_at`, plus the pricing fields
  /// `item_value`, `deposit_amount`, `per_day_charge`, `insurance_amount`,
  /// `insurance_type`.
  factory ItemModel.fromJson(Map<String, dynamic> j) => ItemModel(
    id: (j['id'] as num).toInt(),
    title: j['title'] as String? ?? '',
    description: j['description'] as String?,
    imageUrl: j['image_url'] as String?,
    category: j['category'] as String?,
    condition: j['condition'] as String? ?? 'good',
    ownerId: (j['owner_id'] as num).toInt(),
    isGroupItem: j['is_group_item'] as bool? ?? false,
    groupName: j['group_name'] as String?,
    isAvailable: j['is_available'] as bool? ?? true,
    isOnLoan: j['is_on_loan'] as bool? ?? false,
    ownerName: j['owner_name'] as String? ?? '',
    ownerAvatar: j['owner_avatar'] as String?,
    createdAt: DateTime.tryParse('${j['created_at']}'),
    activeLoan: j['active_loan'] is Map<String, dynamic>
        ? ItemLoanInfo.fromJson(j['active_loan'] as Map<String, dynamic>)
        : null,
    itemValue: _num(j['item_value']),
    depositAmount: _num(j['deposit_amount']),
    perDayCharge: _num(j['per_day_charge']),
    insuranceAmount: _num(j['insurance_amount']),
    insuranceType: j['insurance_type'] as String? ?? 'per_loan',
    minBorrowerRating: _num(j['min_borrower_rating']),
    pickupZone: j['pickup_zone'] as String?,
    isExamEssential: j['is_exam_essential'] == true || j['is_exam_essential'] == 1,
    isFeatured: j['is_featured'] == true || j['is_featured'] == 1,
    sponsorLabel: j['sponsor_label'] as String?,
    borrowCount: (j['borrow_count'] as num?)?.toInt() ?? 0,
    ownerVerified: j['owner_verified'] == true || j['owner_verified'] == 1,
  );

  /// Reads a DECIMAL column, which arrives as a float8 or a string.
  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  /// Converts this [ItemModel] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'image_url': imageUrl,
    'category': category,
    'condition': condition,
    'owner_id': ownerId,
    'is_group_item': isGroupItem,
    'group_name': groupName,
    'is_available': isAvailable,
    'is_on_loan': isOnLoan,
    'owner_name': ownerName,
    'owner_avatar': ownerAvatar,
    'created_at': createdAt?.toIso8601String(),
    'active_loan': activeLoan?.toJson(),
    'item_value': itemValue,
    'deposit_amount': depositAmount,
    'per_day_charge': perDayCharge,
    'insurance_amount': insuranceAmount,
    'insurance_type': insuranceType,
    'min_borrower_rating': minBorrowerRating,
    'pickup_zone': pickupZone,
    'is_exam_essential': isExamEssential,
    'is_featured': isFeatured,
    'sponsor_label': sponsorLabel,
    'borrow_count': borrowCount,
    'owner_verified': ownerVerified,
  };

  /// Returns a copy of this [ItemModel] with the given fields replaced.
  ///
  /// Any parameter left as `null` retains the existing value.
  ItemModel copyWith({
    int? id,
    String? title,
    String? description,
    String? imageUrl,
    String? category,
    String? condition,
    int? ownerId,
    bool? isGroupItem,
    String? groupName,
    bool? isAvailable,
    bool? isOnLoan,
    String? ownerName,
    String? ownerAvatar,
    DateTime? createdAt,
    ItemLoanInfo? activeLoan,
    double? itemValue,
    double? depositAmount,
    double? perDayCharge,
    double? insuranceAmount,
    String? insuranceType,
    double? minBorrowerRating,
    String? pickupZone,
    bool? isExamEssential,
    bool? isFeatured,
    String? sponsorLabel,
    int? borrowCount,
    bool? ownerVerified,
  }) => ItemModel(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    imageUrl: imageUrl ?? this.imageUrl,
    category: category ?? this.category,
    condition: condition ?? this.condition,
    ownerId: ownerId ?? this.ownerId,
    isGroupItem: isGroupItem ?? this.isGroupItem,
    groupName: groupName ?? this.groupName,
    isAvailable: isAvailable ?? this.isAvailable,
    isOnLoan: isOnLoan ?? this.isOnLoan,
    ownerName: ownerName ?? this.ownerName,
    ownerAvatar: ownerAvatar ?? this.ownerAvatar,
    createdAt: createdAt ?? this.createdAt,
    activeLoan: activeLoan ?? this.activeLoan,
    itemValue: itemValue ?? this.itemValue,
    depositAmount: depositAmount ?? this.depositAmount,
    perDayCharge: perDayCharge ?? this.perDayCharge,
    insuranceAmount: insuranceAmount ?? this.insuranceAmount,
    insuranceType: insuranceType ?? this.insuranceType,
    minBorrowerRating: minBorrowerRating ?? this.minBorrowerRating,
    pickupZone: pickupZone ?? this.pickupZone,
    isExamEssential: isExamEssential ?? this.isExamEssential,
    isFeatured: isFeatured ?? this.isFeatured,
    sponsorLabel: sponsorLabel ?? this.sponsorLabel,
    borrowCount: borrowCount ?? this.borrowCount,
    ownerVerified: ownerVerified ?? this.ownerVerified,
  );
}
