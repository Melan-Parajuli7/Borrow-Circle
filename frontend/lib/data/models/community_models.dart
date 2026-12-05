/// Composite borrower/owner trust metrics returned by `/users/:id/trust`.
class TrustProfile {
  final int userId;
  final String fullName;
  final String studentIdStatus;
  final bool verifiedEmail;
  final int overdueStrikes;
  final bool isBanned;
  final int completedLoans;
  final int onTimeReturns;
  final int onTimeRate;
  final double avgRating;
  final int reviewCount;
  final int trustScore;

  const TrustProfile({
    required this.userId,
    this.fullName = '',
    this.studentIdStatus = 'unverified',
    this.verifiedEmail = true,
    this.overdueStrikes = 0,
    this.isBanned = false,
    this.completedLoans = 0,
    this.onTimeReturns = 0,
    this.onTimeRate = 100,
    this.avgRating = 0,
    this.reviewCount = 0,
    this.trustScore = 80,
  });

  bool get isStudentVerified => studentIdStatus == 'verified';

  factory TrustProfile.fromJson(Map<String, dynamic> j) => TrustProfile(
    userId: (j['user_id'] as num?)?.toInt() ?? 0,
    fullName: j['full_name'] as String? ?? '',
    studentIdStatus: j['student_id_status'] as String? ?? 'unverified',
    verifiedEmail: j['verified_email'] == true || j['verified_email'] == 1,
    overdueStrikes: (j['overdue_strikes'] as num?)?.toInt() ?? 0,
    isBanned: j['is_banned'] == true || j['is_banned'] == 1,
    completedLoans: (j['completed_loans'] as num?)?.toInt() ?? 0,
    onTimeReturns: (j['on_time_returns'] as num?)?.toInt() ?? 0,
    onTimeRate: (j['on_time_rate'] as num?)?.toInt() ?? 100,
    avgRating: (j['avg_rating'] as num?)?.toDouble() ?? 0,
    reviewCount: (j['review_count'] as num?)?.toInt() ?? 0,
    trustScore: (j['trust_score'] as num?)?.toInt() ?? 80,
  );
}

/// Dispute record attached to a loan (`/loans/:id/disputes`).
class DisputeModel {
  final int id;
  final int loanId;
  final int reporterId;
  final String reporterName;
  final String reason;
  final String? description;
  final String? evidencePhotoUrl;
  final String status;
  final String? resolution;
  final String? adminNotes;
  final DateTime? createdAt;

  const DisputeModel({
    required this.id,
    required this.loanId,
    required this.reporterId,
    this.reporterName = '',
    required this.reason,
    this.description,
    this.evidencePhotoUrl,
    this.status = 'open',
    this.resolution,
    this.adminNotes,
    this.createdAt,
  });

  factory DisputeModel.fromJson(Map<String, dynamic> j) => DisputeModel(
    id: (j['id'] as num?)?.toInt() ?? 0,
    loanId: (j['loan_id'] as num?)?.toInt() ?? 0,
    reporterId: (j['reporter_id'] as num?)?.toInt() ?? 0,
    reporterName: j['reporter_name'] as String? ?? '',
    reason: j['reason'] as String? ?? 'other',
    description: j['description'] as String?,
    evidencePhotoUrl: j['evidence_photo_url'] as String?,
    status: j['status'] as String? ?? 'open',
    resolution: j['resolution'] as String?,
    adminNotes: j['admin_notes'] as String?,
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );
}

/// "Wanted" board entry (`/wanted`).
class WantedRequestModel {
  final int id;
  final int requesterId;
  final String requesterName;
  final String? requesterAvatar;
  final String requesterStudentIdStatus;
  final String title;
  final String? category;
  final String? notes;
  final String? neededFrom;
  final String? neededTo;
  final String status;
  final DateTime? createdAt;

  const WantedRequestModel({
    required this.id,
    required this.requesterId,
    this.requesterName = '',
    this.requesterAvatar,
    this.requesterStudentIdStatus = 'unverified',
    required this.title,
    this.category,
    this.notes,
    this.neededFrom,
    this.neededTo,
    this.status = 'open',
    this.createdAt,
  });

  bool get isVerified => requesterStudentIdStatus == 'verified';

  factory WantedRequestModel.fromJson(Map<String, dynamic> j) =>
      WantedRequestModel(
        id: (j['id'] as num?)?.toInt() ?? 0,
        requesterId: (j['requester_id'] as num?)?.toInt() ?? 0,
        requesterName: j['requester_name'] as String? ?? '',
        requesterAvatar: j['requester_avatar'] as String?,
        requesterStudentIdStatus:
            j['requester_student_id_status'] as String? ?? 'unverified',
        title: j['title'] as String? ?? '',
        category: j['category'] as String?,
        notes: j['notes'] as String?,
        neededFrom: j['needed_from'] as String?,
        neededTo: j['needed_to'] as String?,
        status: j['status'] as String? ?? 'open',
        createdAt: DateTime.tryParse('${j['created_at']}'),
      );
}
