/// A user account as seen by the admin, with activity counts.
///
/// Returned by `GET /api/admin/users` (list) and `GET /api/admin/users/:id`
/// (detail). Keys follow the backend's snake_case JSON.
class AdminUser {
  /// Unique identifier of the user.
  final int id;

  /// Full display name of the user.
  final String fullName;

  /// Email address of the user (used for login).
  final String email;

  /// Role of the user: `'user'` or `'admin'`.
  final String role;

  /// Avatar file name (stored on backend), if any.
  final String? avatar;

  /// Timestamp when the account was created.
  final DateTime? createdAt;

  /// Number of items the user owns.
  final int itemsCount;

  /// Number of borrow requests the user has sent.
  final int requestsCount;

  /// Number of loans the user is part of (as borrower or owner).
  final int loansCount;

  /// Creates an [AdminUser] with the given properties.
  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.role = 'user',
    this.avatar,
    this.createdAt,
    this.itemsCount = 0,
    this.requestsCount = 0,
    this.loansCount = 0,
  });

  /// Whether this account is an administrator.
  bool get isAdmin => role == 'admin';

  /// The user's initials for avatar placeholders ("Nabin Dhakal" -> "ND").
  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  /// Creates an [AdminUser] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `full_name`, `email`, `role`, `avatar`, `created_at`,
  /// plus the activity counts `items_count`, `requests_count`, `loans_count`.
  factory AdminUser.fromJson(Map<String, dynamic> j) => AdminUser(
    id: (j['id'] as num).toInt(),
    fullName: j['full_name'] as String? ?? '',
    email: j['email'] as String? ?? '',
    role: j['role'] as String? ?? 'user',
    avatar: j['avatar'] as String?,
    createdAt: DateTime.tryParse('${j['created_at']}'),
    itemsCount: (j['items_count'] as num?)?.toInt() ?? 0,
    requestsCount: (j['requests_count'] as num?)?.toInt() ?? 0,
    loansCount: (j['loans_count'] as num?)?.toInt() ?? 0,
  );

  /// Converts this [AdminUser] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'role': role,
    'avatar': avatar,
    'created_at': createdAt?.toIso8601String(),
    'items_count': itemsCount,
    'requests_count': requestsCount,
    'loans_count': loansCount,
  };

  /// Returns a copy of this [AdminUser] with the given fields replaced.
  ///
  /// Any parameter left as `null` retains the existing value.
  AdminUser copyWith({
    int? id,
    String? fullName,
    String? email,
    String? role,
    String? avatar,
    DateTime? createdAt,
    int? itemsCount,
    int? requestsCount,
    int? loansCount,
  }) => AdminUser(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    email: email ?? this.email,
    role: role ?? this.role,
    avatar: avatar ?? this.avatar,
    createdAt: createdAt ?? this.createdAt,
    itemsCount: itemsCount ?? this.itemsCount,
    requestsCount: requestsCount ?? this.requestsCount,
    loansCount: loansCount ?? this.loansCount,
  );
}
