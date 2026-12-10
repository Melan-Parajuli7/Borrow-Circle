/// Loan model representing a borrowing/lending transaction.
///
/// Contains loan details, participants, dates, status, and handover information.
class LoanModel {
  /// Unique identifier of the loan.
  final int id;

  /// Associated request ID that created this loan.
  final int requestId;

  /// Item ID being borrowed.
  final int itemId;

  /// Borrower's user ID.
  final int borrowerId;

  /// Owner's user ID.
  final int ownerId;

  /// Start date of the loan (YYYY-MM-DD format).
  final String startDate;

  /// End date of the loan (YYYY-MM-DD format).
  final String endDate;

  /// Loan status (active, returned, overdue).
  final String status;

  /// Detailed loan stage (awaiting_handover, on_loan, overdue, returned).
  final String stage;

  /// Timestamp when the item was handed over.
  final DateTime? handedOverAt;

  /// Timestamp when the item was returned.
  final DateTime? returnedAt;

  /// Title of the borrowed item.
  final String itemTitle;

  /// Item image URL, if any.
  final String? itemImage;

  /// Borrower's display name.
  final String borrowerName;

  /// Borrower's avatar file name, if any.
  final String? borrowerAvatar;

  /// Owner's display name.
  final String ownerName;

  /// Owner's avatar file name, if any.
  final String? ownerAvatar;

  /// 6-digit handover code (only sent to borrower during awaiting_handover stage).
  final String? handoverCode;

  /// What the item is worth (used to calculate deposit and insurance).
  final double itemValue;

  /// Refundable deposit the borrower must pay (20% of [itemValue]).
  final double depositAmount;

  /// Non-refundable insurance premium for this loan (5%/week of [itemValue]).
  final double insuranceAmount;

  /// Per-day rent the lister set, frozen on the loan when it was created.
  final double perDayCharge;

  /// How many days the rent covers (both ends included).
  final int rentalDays;

  /// Total rent: [perDayCharge] x [rentalDays].
  final double rentalTotal;

  /// Whether the borrower paid the [perDayCharge] rent.
  final bool rentalPaid;

  /// How the rent was paid (wallet / card / bank), if it was.
  final String? rentalMethod;

  /// Gateway reference of the rent payment.
  final String? rentalReference;

  /// When the rent was paid.
  final DateTime? rentalPaidAt;

  /// Whether the borrower paid the [depositAmount].
  final bool depositPaid;

  /// Whether the borrower paid the [insuranceAmount].
  final bool insurancePaid;

  /// Whether the [depositAmount] was handed back to the borrower.
  final bool depositRefunded;

  /// How the deposit was paid (wallet / card / bank), if it was.
  final String? depositMethod;

  /// How the insurance was paid (wallet / card / bank), if it was.
  final String? insuranceMethod;

  /// Gateway reference for the deposit payment.
  final String? depositReference;

  /// Gateway reference for the insurance payment.
  final String? insuranceReference;

  /// Gateway reference for the deposit refund.
  final String? refundReference;

  /// When the deposit was paid.
  final DateTime? depositPaidAt;

  /// When the insurance was paid.
  final DateTime? insurancePaidAt;

  /// When the deposit was refunded.
  final DateTime? depositRefundedAt;

  /// Condition photo recorded at handover.
  final String? handoverPhotoUrl;

  /// Condition photo recorded at return.
  final String? returnPhotoUrl;

  /// Days past due date (0 when on time).
  final int lateDays;

  /// Accrued late fee calculated from overdue policy.
  final double lateFee;

  /// Whether deposit was forfeited due to overdue / damage policy.
  final bool depositForfeited;

  /// Creates a [LoanModel] with the given properties.
  const LoanModel({
    required this.id,
    required this.requestId,
    required this.itemId,
    required this.borrowerId,
    required this.ownerId,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.stage,
    this.handedOverAt,
    this.returnedAt,
    this.itemTitle = '',
    this.itemImage,
    this.borrowerName = '',
    this.borrowerAvatar,
    this.ownerName = '',
    this.ownerAvatar,
    this.handoverCode,
    this.itemValue = 0,
    this.depositAmount = 0,
    this.insuranceAmount = 0,
    this.perDayCharge = 0,
    this.rentalDays = 0,
    this.rentalTotal = 0,
    this.rentalPaid = false,
    this.rentalMethod,
    this.rentalReference,
    this.rentalPaidAt,
    this.depositPaid = false,
    this.insurancePaid = false,
    this.depositRefunded = false,
    this.depositMethod,
    this.insuranceMethod,
    this.depositReference,
    this.insuranceReference,
    this.refundReference,
    this.depositPaidAt,
    this.insurancePaidAt,
    this.depositRefundedAt,
    this.handoverPhotoUrl,
    this.returnPhotoUrl,
    this.lateDays = 0,
    this.lateFee = 0,
    this.depositForfeited = false,
  });

  /// Creates a [LoanModel] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `request_id`, `item_id`, `borrower_id`, `owner_id`,
  /// `start_date`, `end_date`, `status`, `stage`, `handed_over_at`, `returned_at`,
  /// `item_title`, `item_image`, `borrower_name`, `borrower_avatar`,
  /// `owner_name`, `owner_avatar`, `handover_code`, plus the deposit and
  /// insurance fields (`deposit_amount`, `insurance_amount`, `deposit_paid`,
  /// `insurance_paid`, `deposit_refunded`, ...).
  factory LoanModel.fromJson(Map<String, dynamic> j) => LoanModel(
    id: (j['id'] as num).toInt(),
    requestId: (j['request_id'] as num).toInt(),
    itemId: (j['item_id'] as num).toInt(),
    borrowerId: (j['borrower_id'] as num).toInt(),
    ownerId: (j['owner_id'] as num).toInt(),
    startDate: j['start_date'] as String? ?? '',
    endDate: j['end_date'] as String? ?? '',
    status: j['status'] as String? ?? 'active',
    stage: j['stage'] as String? ?? 'awaiting_handover',
    handedOverAt: DateTime.tryParse('${j['handed_over_at']}'),
    returnedAt: DateTime.tryParse('${j['returned_at']}'),
    itemTitle: j['item_title'] as String? ?? '',
    itemImage: j['item_image'] as String?,
    borrowerName: j['borrower_name'] as String? ?? '',
    borrowerAvatar: j['borrower_avatar'] as String?,
    ownerName: j['owner_name'] as String? ?? '',
    ownerAvatar: j['owner_avatar'] as String?,
    handoverCode: j['handover_code'] as String?,
    itemValue: _toDouble(j['item_value']),
    depositAmount: _toDouble(j['deposit_amount']),
    insuranceAmount: _toDouble(j['insurance_amount']),
    perDayCharge: _toDouble(j['per_day_charge']),
    rentalDays: _toInt(j['rental_days']),
    rentalTotal: _toDouble(j['rental_total']),
    rentalPaid: j['rental_paid'] as bool? ?? false,
    rentalMethod: j['rental_method'] as String?,
    rentalReference: j['rental_reference'] as String?,
    rentalPaidAt: DateTime.tryParse('${j['rental_paid_at']}'),
    depositPaid: j['deposit_paid'] as bool? ?? false,
    insurancePaid: j['insurance_paid'] as bool? ?? false,
    depositRefunded: j['deposit_refunded'] as bool? ?? false,
    depositMethod: j['deposit_method'] as String?,
    insuranceMethod: j['insurance_method'] as String?,
    depositReference: j['deposit_reference'] as String?,
    insuranceReference: j['insurance_reference'] as String?,
    refundReference: j['refund_reference'] as String?,
    depositPaidAt: DateTime.tryParse('${j['deposit_paid_at']}'),
    insurancePaidAt: DateTime.tryParse('${j['insurance_paid_at']}'),
    depositRefundedAt: DateTime.tryParse('${j['deposit_refunded_at']}'),
    handoverPhotoUrl: j['handover_photo_url'] as String?,
    returnPhotoUrl: j['return_photo_url'] as String?,
    lateDays: _toInt(j['late_days']),
    lateFee: _toDouble(j['late_fee']),
    depositForfeited: j['deposit_forfeited'] == true || j['deposit_forfeited'] == 1,
  );

  /// Converts this [LoanModel] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'request_id': requestId,
    'item_id': itemId,
    'borrower_id': borrowerId,
    'owner_id': ownerId,
    'start_date': startDate,
    'end_date': endDate,
    'status': status,
    'stage': stage,
    'handed_over_at': handedOverAt?.toIso8601String(),
    'returned_at': returnedAt?.toIso8601String(),
    'item_title': itemTitle,
    'item_image': itemImage,
    'borrower_name': borrowerName,
    'borrower_avatar': borrowerAvatar,
    'owner_name': ownerName,
    'owner_avatar': ownerAvatar,
    'handover_code': handoverCode,
    'item_value': itemValue,
    'deposit_amount': depositAmount,
    'insurance_amount': insuranceAmount,
    'per_day_charge': perDayCharge,
    'rental_days': rentalDays,
    'rental_total': rentalTotal,
    'rental_paid': rentalPaid,
    'rental_method': rentalMethod,
    'rental_reference': rentalReference,
    'rental_paid_at': rentalPaidAt?.toIso8601String(),
    'deposit_paid': depositPaid,
    'insurance_paid': insurancePaid,
    'deposit_refunded': depositRefunded,
    'deposit_method': depositMethod,
    'insurance_method': insuranceMethod,
    'deposit_reference': depositReference,
    'insurance_reference': insuranceReference,
    'refund_reference': refundReference,
    'deposit_paid_at': depositPaidAt?.toIso8601String(),
    'insurance_paid_at': insurancePaidAt?.toIso8601String(),
    'deposit_refunded_at': depositRefundedAt?.toIso8601String(),
    'handover_photo_url': handoverPhotoUrl,
    'return_photo_url': returnPhotoUrl,
    'late_days': lateDays,
    'late_fee': lateFee,
    'deposit_forfeited': depositForfeited,
  };

  /// Money arrives from the API as a number or a numeric string.
  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0;
    return 0;
  }

  /// Whole numbers arrive from the API as ints or numeric strings.
  static int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  /// Whether the loan has any money attached to it at all.
  bool get hasCharges =>
      depositAmount > 0 || insuranceAmount > 0 || rentalTotal > 0;

  /// Whether the loan carries a per-day rent (the lister set one).
  bool get hasRental => rentalTotal > 0;

  /// Whether every charge has been settled.
  bool get chargesSettled =>
      (depositAmount <= 0 || depositPaid) &&
      (insuranceAmount <= 0 || insurancePaid) &&
      (rentalTotal <= 0 || rentalPaid);

  /// What the borrower still owes before the handover.
  double get amountDue =>
      (depositPaid ? 0 : depositAmount) +
      (insurancePaid ? 0 : insuranceAmount) +
      (rentalPaid ? 0 : rentalTotal);

  /// Total the borrower pays for this loan: deposit + rent + insurance.
  /// The deposit comes back when the item is returned, the rest does not.
  double get totalCharges => depositAmount + rentalTotal + insuranceAmount;

  /// Whether the loan is awaiting handover.
  bool get awaitingHandover => stage == 'awaiting_handover';

  /// Whether the loan is currently active (on loan or overdue).
  bool get isOut => stage == 'on_loan' || stage == 'overdue';

  /// Whether the loan has been returned.
  bool get isReturned => stage == 'returned';

  /// Whether the loan is overdue.
  bool get isOverdue => stage == 'overdue';
}
