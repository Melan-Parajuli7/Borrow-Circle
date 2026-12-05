/// User model representing a registered user in the BorrowCircle application.
///
/// Contains user identification, profile information, and authentication-related data.
class UserModel {
  /// Unique identifier of the user.
  final int id;

  /// Full display name of the user.
  final String fullName;

  /// Email address of the user (used for login).
  final String email;

  /// Role of the user (e.g., 'user', 'admin').
  final String role;

  /// Avatar file name (stored on backend), if any.
  final String? avatar;

  /// Uploaded student ID card URL, if any.
  final String? studentIdUrl;

  /// Verification status: `unverified`, `pending`, `verified`, `rejected`.
  final String studentIdStatus;

  /// Accumulated late-return strikes (auto-restricted at 3).
  final int overdueStrikes;

  /// Whether the account is restricted from new borrows/listings.
  final bool isBanned;

  /// Optional reason shown if [isBanned] is true.
  final String? banReason;

  /// Timestamp when the user account was created.
  final DateTime? createdAt;

  /// Whether the student's ID card has been verified.
  bool get isStudentVerified => studentIdStatus == 'verified';

  /// Creates a [UserModel] with the given properties.
  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.role = 'user',
    this.avatar,
    this.studentIdUrl,
    this.studentIdStatus = 'unverified',
    this.overdueStrikes = 0,
    this.isBanned = false,
    this.banReason,
    this.createdAt,
  });

  /// Creates a [UserModel] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `full_name`, `email`, `role`, `avatar`, `created_at`.
  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
    id: (j['id'] as num).toInt(),
    fullName: j['full_name'] as String? ?? '',
    email: j['email'] as String? ?? '',
    role: j['role'] as String? ?? 'user',
    avatar: j['avatar'] as String?,
    studentIdUrl: j['student_id_url'] as String?,
    studentIdStatus: j['student_id_status'] as String? ?? 'unverified',
    overdueStrikes: (j['overdue_strikes'] as num?)?.toInt() ?? 0,
    isBanned: j['is_banned'] == true || j['is_banned'] == 1,
    banReason: j['ban_reason'] as String?,
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );

  /// Converts this [UserModel] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'role': role,
    'avatar': avatar,
    'student_id_url': studentIdUrl,
    'student_id_status': studentIdStatus,
    'overdue_strikes': overdueStrikes,
    'is_banned': isBanned,
    'ban_reason': banReason,
    'created_at': createdAt?.toIso8601String(),
  };

  /// Returns the user's initials for avatar placeholder (e.g., "Nabin Dhakal" -> "ND").
  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  /// Returns a copy of this [UserModel] with the given fields replaced.
  ///
  /// Any parameter left as `null` retains the existing value.
  UserModel copyWith({
    int? id,
    String? fullName,
    String? email,
    String? role,
    String? avatar,
    String? studentIdUrl,
    String? studentIdStatus,
    int? overdueStrikes,
    bool? isBanned,
    String? banReason,
    DateTime? createdAt,
  }) => UserModel(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    email: email ?? this.email,
    role: role ?? this.role,
    avatar: avatar ?? this.avatar,
    studentIdUrl: studentIdUrl ?? this.studentIdUrl,
    studentIdStatus: studentIdStatus ?? this.studentIdStatus,
    overdueStrikes: overdueStrikes ?? this.overdueStrikes,
    isBanned: isBanned ?? this.isBanned,
    banReason: banReason ?? this.banReason,
    createdAt: createdAt ?? this.createdAt,
  );
}
