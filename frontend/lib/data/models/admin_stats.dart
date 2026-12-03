/// Platform-wide counters shown on the admin dashboard.
///
/// One row from `GET /api/admin/dashboard/stats`. Every counter is a scalar
/// subquery computed by the backend in a single round trip, so this model is
/// populated from `json['stats']`.
class AdminStats {
  /// Total registered non-admin accounts.
  final int totalUsers;

  /// Total accounts with `role = 'admin'`.
  final int totalAdmins;

  /// Total item listings.
  final int totalItems;

  /// Listings that are currently available for borrowing.
  final int availableItems;

  /// Total borrow requests.
  final int totalRequests;

  /// Requests still awaiting a decision.
  final int pendingRequests;

  /// Total loans (any stage).
  final int totalLoans;

  /// Loans handed out and not yet returned.
  final int activeLoans;

  /// Loans that have come back.
  final int returnedLoans;

  /// Total reviews.
  final int totalReviews;

  /// Total chat messages platform-wide.
  final int totalMessages;

  /// Support conversations between users and admins.
  final int supportChats;

  /// Unread messages across support conversations.
  final int supportUnread;

  /// Creates an [AdminStats] with the given properties.
  const AdminStats({
    required this.totalUsers,
    required this.totalAdmins,
    required this.totalItems,
    required this.availableItems,
    required this.totalRequests,
    required this.pendingRequests,
    required this.totalLoans,
    required this.activeLoans,
    required this.returnedLoans,
    required this.totalReviews,
    required this.totalMessages,
    required this.supportChats,
    required this.supportUnread,
  });

  /// Creates an [AdminStats] from a JSON map as returned by the API.
  ///
  /// Expects snake_case keys: `total_users`, `total_admins`, `total_items`,
  /// `available_items`, `total_requests`, `pending_requests`, `total_loans`,
  /// `active_loans`, `returned_loans`, `total_reviews`, `total_messages`,
  /// `support_chats`, `support_unread`.
  factory AdminStats.fromJson(Map<String, dynamic> j) => AdminStats(
    totalUsers: (j['total_users'] as num?)?.toInt() ?? 0,
    totalAdmins: (j['total_admins'] as num?)?.toInt() ?? 0,
    totalItems: (j['total_items'] as num?)?.toInt() ?? 0,
    availableItems: (j['available_items'] as num?)?.toInt() ?? 0,
    totalRequests: (j['total_requests'] as num?)?.toInt() ?? 0,
    pendingRequests: (j['pending_requests'] as num?)?.toInt() ?? 0,
    totalLoans: (j['total_loans'] as num?)?.toInt() ?? 0,
    activeLoans: (j['active_loans'] as num?)?.toInt() ?? 0,
    returnedLoans: (j['returned_loans'] as num?)?.toInt() ?? 0,
    totalReviews: (j['total_reviews'] as num?)?.toInt() ?? 0,
    totalMessages: (j['total_messages'] as num?)?.toInt() ?? 0,
    supportChats: (j['support_chats'] as num?)?.toInt() ?? 0,
    supportUnread: (j['support_unread'] as num?)?.toInt() ?? 0,
  );

  /// Converts this [AdminStats] into a JSON map.
  Map<String, dynamic> toJson() => {
    'total_users': totalUsers,
    'total_admins': totalAdmins,
    'total_items': totalItems,
    'available_items': availableItems,
    'total_requests': totalRequests,
    'pending_requests': pendingRequests,
    'total_loans': totalLoans,
    'active_loans': activeLoans,
    'returned_loans': returnedLoans,
    'total_reviews': totalReviews,
    'total_messages': totalMessages,
    'support_chats': supportChats,
    'support_unread': supportUnread,
  };
}
