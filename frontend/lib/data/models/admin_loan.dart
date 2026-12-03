/// A loan as seen by the admin.
///
/// Returned by `GET /api/admin/loans`. Admins can read every loan record,
/// including the handover code and money state. Keys follow the backend's
/// snake_case JSON.
class AdminLoan {
  /// Unique identifier of the loan.
  final int id;

  /// The item that is out on loan.
  final int itemId;

  /// Title of the loaned item.
  final String itemTitle;

  /// Image URL of the item, if any.
  final String? itemImage;

  /// The borrower of the item.
  final int borrowerId;

  /// Display name of the borrower.
  final String borrowerName;

  /// Avatar file name of the borrower, if any.
  final String? borrowerAvatar;

  /// The owner of the item.
  final int ownerId;

  /// Display name of the owner.
  final String ownerName;

  /// Avatar file name of the owner, if any.
  final String? ownerAvatar;

  /// First day of the loan (YYYY-MM-DD).
  final String startDate;

  /// Day the item is due back (YYYY-MM-DD).
  final String endDate;

  /// One-time handover code shown at handover, if any.
  final String? handoverCode;

  /// When the item was handed over, if recorded.
  final DateTime? handedOverAt;

  /// When the item was returned, if recorded.
  final DateTime? returnedAt;

  /// Status of the loan: active, overdue, returned.
  final String status;

  /// Stage of the loan: awaiting_handover, on_loan, overdue, returned.
  final String stage;

  /// Timestamp when the loan was created.
  final DateTime? createdAt;

  /// Creates an [AdminLoan] with the given properties.
  const AdminLoan({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    this.itemImage,
    required this.borrowerId,
    required this.borrowerName,
    this.borrowerAvatar,
    required this.ownerId,
    required this.ownerName,
    this.ownerAvatar,
    required this.startDate,
    required this.endDate,
    this.handoverCode,
    this.handedOverAt,
    this.returnedAt,
    this.status = 'active',
    this.stage = 'awaiting_handover',
    this.createdAt,
  });

  /// Whether the loan is currently out (handed over, not returned).
  bool get isActive =>
      status == 'active' || status == 'overdue' || stage == 'on_loan';

  /// Creates an [AdminLoan] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `item_id`, `item_title`, `item_image`,
  /// `borrower_id`, `borrower_name`, `borrower_avatar`, `owner_id`,
  /// `owner_name`, `owner_avatar`, `start_date`, `end_date`,
  /// `handover_code`, `handed_over_at`, `returned_at`, `status`, `stage`,
  /// `created_at`.
  factory AdminLoan.fromJson(Map<String, dynamic> j) => AdminLoan(
    id: (j['id'] as num).toInt(),
    itemId: (j['item_id'] as num).toInt(),
    itemTitle: j['item_title'] as String? ?? '',
    itemImage: j['item_image'] as String?,
    borrowerId: (j['borrower_id'] as num).toInt(),
    borrowerName: j['borrower_name'] as String? ?? '',
    borrowerAvatar: j['borrower_avatar'] as String?,
    ownerId: (j['owner_id'] as num).toInt(),
    ownerName: j['owner_name'] as String? ?? '',
    ownerAvatar: j['owner_avatar'] as String?,
    startDate: j['start_date'] as String? ?? '',
    endDate: j['end_date'] as String? ?? '',
    handoverCode: j['handover_code'] as String?,
    handedOverAt: DateTime.tryParse('${j['handed_over_at']}'),
    returnedAt: DateTime.tryParse('${j['returned_at']}'),
    status: j['status'] as String? ?? 'active',
    stage: j['stage'] as String? ?? 'awaiting_handover',
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );

  /// Converts this [AdminLoan] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'item_id': itemId,
    'item_title': itemTitle,
    'item_image': itemImage,
    'borrower_id': borrowerId,
    'borrower_name': borrowerName,
    'borrower_avatar': borrowerAvatar,
    'owner_id': ownerId,
    'owner_name': ownerName,
    'owner_avatar': ownerAvatar,
    'start_date': startDate,
    'end_date': endDate,
    'handover_code': handoverCode,
    'handed_over_at': handedOverAt?.toIso8601String(),
    'returned_at': returnedAt?.toIso8601String(),
    'status': status,
    'stage': stage,
    'created_at': createdAt?.toIso8601String(),
  };
}
