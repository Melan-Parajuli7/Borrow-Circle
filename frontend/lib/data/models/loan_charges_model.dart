import 'json_helpers.dart';

/// The deposit / insurance quote for a loan or a borrow request.
///
/// Comes from `GET /api/loans/:id/charges` or `GET /api/requests/:id/charges`.
class LoanCharges {
  /// Id of the loan the charges belong to (0 for a request quote).
  final int loanId;

  /// Id of the borrow request the quote was made for (0 when unknown).
  final int requestId;

  /// What the item is worth.
  final double itemValue;

  /// Refundable deposit (20% of [itemValue]).
  final double depositAmount;

  /// Non-refundable insurance premium (5% of [itemValue] per week).
  final double insuranceAmount;

  /// Per-day rent of the item, frozen on the loan when it was created.
  final double perDayCharge;

  /// How many days the rent covers (both ends included).
  final int rentalDays;

  /// Total rent: [perDayCharge] x [rentalDays].
  final double rentalTotal;

  /// Whether the rent has been paid.
  final bool rentalPaid;

  /// Whether the deposit has been paid.
  final bool depositPaid;

  /// Whether the insurance has been paid.
  final bool insurancePaid;

  /// Whether the deposit has been handed back.
  final bool depositRefunded;

  /// How the deposit was paid, if it was.
  final String? depositMethod;

  /// How the insurance was paid, if it was.
  final String? insuranceMethod;

  /// Gateway reference of the deposit payment.
  final String? depositReference;

  /// Gateway reference of the insurance payment.
  final String? insuranceReference;

  /// Gateway reference of the refund.
  final String? refundReference;

  /// When the deposit was paid.
  final DateTime? depositPaidAt;

  /// When the insurance was paid.
  final DateTime? insurancePaidAt;

  /// When the deposit was refunded.
  final DateTime? depositRefundedAt;

  /// Loan stage the charges belong to (only present for a loan quote).
  final String? stage;

  /// Creates a [LoanCharges] quote.
  const LoanCharges({
    this.loanId = 0,
    this.requestId = 0,
    this.itemValue = 0,
    this.depositAmount = 0,
    this.insuranceAmount = 0,
    this.perDayCharge = 0,
    this.rentalDays = 0,
    this.rentalTotal = 0,
    this.rentalPaid = false,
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
    this.stage,
  });

  /// Creates a [LoanCharges] from a JSON map as returned by the API.
  factory LoanCharges.fromJson(Map<String, dynamic> j) => LoanCharges(
    loanId: (j['loan_id'] as num?)?.toInt() ?? 0,
    requestId: (j['request_id'] as num?)?.toInt() ?? 0,
    itemValue: _num(j['item_value']),
    depositAmount: _num(j['deposit_amount']),
    insuranceAmount: _num(j['insurance_amount']),
    perDayCharge: _num(j['per_day_charge']),
    rentalDays: _int(j['rental_days']),
    rentalTotal: _num(j['rental_total']),
    rentalPaid: parseBool(j['rental_paid']),
    depositPaid: parseBool(j['deposit_paid']),
    insurancePaid: parseBool(j['insurance_paid']),
    depositRefunded: parseBool(j['deposit_refunded']),
    depositMethod: j['deposit_method'] as String?,
    insuranceMethod: j['insurance_method'] as String?,
    depositReference: j['deposit_reference'] as String?,
    insuranceReference: j['insurance_reference'] as String?,
    refundReference: j['refund_reference'] as String?,
    depositPaidAt: DateTime.tryParse('${j['deposit_paid_at']}'),
    insurancePaidAt: DateTime.tryParse('${j['insurance_paid_at']}'),
    depositRefundedAt: DateTime.tryParse('${j['deposit_refunded_at']}'),
    stage: j['stage'] as String?,
  );

  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  /// Whole numbers arrive from the API as ints or numeric strings.
  static int _int(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  /// Whether there is anything to pay at all.
  bool get hasCharges =>
      depositAmount > 0 || insuranceAmount > 0 || rentalTotal > 0;

  /// Whether the loan carries a per-day rent (the lister set one).
  bool get hasRental => rentalTotal > 0;

  /// Everything the borrower pays for this loan.
  double get totalAmount => depositAmount + rentalTotal + insuranceAmount;

  /// Deposit + rent + insurance that is still outstanding.
  double get amountDue =>
      (depositPaid ? 0 : depositAmount) +
      (insurancePaid ? 0 : insuranceAmount) +
      (rentalPaid ? 0 : rentalTotal);

  /// Whether the deposit can be paid now.
  bool get canPayDeposit => !depositPaid && depositAmount > 0;

  /// The insurance only goes on top of a paid deposit.
  bool get canPayInsurance =>
      !insurancePaid && insuranceAmount > 0 && depositPaid;

  /// The rent sits on top of a paid deposit, like the insurance.
  bool get canPayRental => !rentalPaid && rentalTotal > 0 && depositPaid;

  /// Whether the deposit is waiting to come back.
  bool get refundPending => depositPaid && !depositRefunded;
}
