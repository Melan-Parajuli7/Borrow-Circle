/// A review as seen by the admin.
///
/// Returned by `GET /api/admin/reviews` and `GET /api/admin/reviews/:id`.
/// Admins can read every review and delete them for moderation.
/// Keys follow the backend's snake_case JSON.
class AdminReview {
  /// Unique identifier of the review.
  final int id;

  /// The loan the review was written for.
  final int loanId;

  /// The item being reviewed.
  final int itemId;

  /// Title of the reviewed item.
  final String itemTitle;

  /// The user who wrote the review.
  final int reviewerId;

  /// Display name of the reviewer, if the API returned one.
  final String? reviewerName;

  /// The user being reviewed.
  final int revieweeId;

  /// Display name of the reviewee, if the API returned one.
  final String? revieweeName;

  /// Star rating, 1 to 5.
  final int rating;

  /// Review comment, if any.
  final String? comment;

  /// Timestamp when the review was created.
  final DateTime? createdAt;

  /// Creates an [AdminReview] with the given properties.
  const AdminReview({
    required this.id,
    required this.loanId,
    required this.itemId,
    required this.itemTitle,
    required this.reviewerId,
    this.reviewerName,
    required this.revieweeId,
    this.revieweeName,
    required this.rating,
    this.comment,
    this.createdAt,
  });

  /// Creates an [AdminReview] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `loan_id`, `item_id`, `item_title`, `reviewer_id`,
  /// `reviewee_id`, `rating`, `comment`, `created_at`.
  factory AdminReview.fromJson(Map<String, dynamic> j) => AdminReview(
    id: (j['id'] as num?)?.toInt() ?? 0,
    loanId: (j['loan_id'] as num?)?.toInt() ?? 0,
    itemId: (j['item_id'] as num?)?.toInt() ?? 0,
    itemTitle: j['item_title'] as String? ?? '',
    reviewerId: (j['reviewer_id'] as num?)?.toInt() ?? 0,
    reviewerName: j['reviewer_name'] as String?,
    revieweeId: (j['reviewee_id'] as num?)?.toInt() ?? 0,
    revieweeName: j['reviewee_name'] as String?,
    rating: (j['rating'] as num?)?.toInt() ?? 0,
    comment: j['comment'] as String?,
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );

  /// Converts this [AdminReview] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'loan_id': loanId,
    'item_id': itemId,
    'item_title': itemTitle,
    'reviewer_id': reviewerId,
    'reviewer_name': reviewerName,
    'reviewee_id': revieweeId,
    'reviewee_name': revieweeName,
    'rating': rating,
    'comment': comment,
    'created_at': createdAt?.toIso8601String(),
  };
}
