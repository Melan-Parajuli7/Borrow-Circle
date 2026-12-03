/// A borrow request as seen by the admin.
///
/// Returned by `GET /api/admin/requests`. Admins may read any request and
/// approve or reject pending ones. Keys follow the backend's snake_case JSON.
class AdminRequest {
  /// Unique identifier of the request.
  final int id;

  /// The item being requested.
  final int itemId;

  /// Title of the requested item.
  final String itemTitle;

  /// Image URL of the requested item, if any.
  final String? itemImage;

  /// The user who sent the request.
  final int requesterId;

  /// Display name of the requester.
  final String requesterName;

  /// Avatar file name of the requester, if any.
  final String? requesterAvatar;

  /// First day of the desired borrow period (YYYY-MM-DD).
  final String startDate;

  /// Last day of the desired borrow period (YYYY-MM-DD).
  final String endDate;

  /// Optional message from the requester.
  final String? message;

  /// Status of the request: pending, approved, rejected, cancelled.
  final String status;

  /// Timestamp when the request was created.
  final DateTime? createdAt;

  /// Creates an [AdminRequest] with the given properties.
  const AdminRequest({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    this.itemImage,
    required this.requesterId,
    required this.requesterName,
    this.requesterAvatar,
    required this.startDate,
    required this.endDate,
    this.message,
    this.status = 'pending',
    this.createdAt,
  });

  /// Whether the request can still be decided (only pending requests).
  bool get isDecidable => status == 'pending';

  /// Creates an [AdminRequest] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `item_id`, `item_title`, `item_image`,
  /// `requester_id`, `requester_name`, `requester_avatar`, `start_date`,
  /// `end_date`, `message`, `status`, `created_at`.
  factory AdminRequest.fromJson(Map<String, dynamic> j) => AdminRequest(
    id: (j['id'] as num).toInt(),
    itemId: (j['item_id'] as num).toInt(),
    itemTitle: j['item_title'] as String? ?? '',
    itemImage: j['item_image'] as String?,
    requesterId: (j['requester_id'] as num).toInt(),
    requesterName: j['requester_name'] as String? ?? '',
    requesterAvatar: j['requester_avatar'] as String?,
    startDate: j['start_date'] as String? ?? '',
    endDate: j['end_date'] as String? ?? '',
    message: j['message'] as String?,
    status: j['status'] as String? ?? 'pending',
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );

  /// Converts this [AdminRequest] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'item_id': itemId,
    'item_title': itemTitle,
    'item_image': itemImage,
    'requester_id': requesterId,
    'requester_name': requesterName,
    'requester_avatar': requesterAvatar,
    'start_date': startDate,
    'end_date': endDate,
    'message': message,
    'status': status,
    'created_at': createdAt?.toIso8601String(),
  };
}
