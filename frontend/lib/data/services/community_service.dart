import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../models/community_models.dart';
import '../models/loan_model.dart';
import '../models/user_model.dart';

/// Service backing Trust & Safety, Student ID verification, Loan Disputes /
/// Evidence photos, and the Campus Wanted Board.
class CommunityService {
  CommunityService(this._apiClient);

  final ApiClient _apiClient;

  // ---- Trust & Safety ----

  Future<TrustProfile> getUserTrust(int userId) async {
    final json = await _apiClient.get(AppConstants.userTrustEndpoint(userId));
    return TrustProfile.fromJson(
      Map<String, dynamic>.from(json['trust'] as Map),
    );
  }

  Future<UserModel> uploadStudentId(String filePath) async {
    final json = await _apiClient.multipart(
      'POST',
      AppConstants.uploadStudentIdEndpoint,
      fileField: 'student_id',
      filePath: filePath,
    );
    return UserModel.fromJson(Map<String, dynamic>.from(json['user'] as Map));
  }

  Future<void> reportUser(
    int userId, {
    required String reason,
    String? details,
  }) async {
    await _apiClient.post(
      AppConstants.reportUserEndpoint(userId),
      body: {
        'reason': reason,
        if (details != null && details.trim().isNotEmpty)
          'details': details.trim(),
      },
    );
  }

  Future<void> blockUser(int userId) async {
    await _apiClient.post(AppConstants.blockUserEndpoint(userId));
  }

  Future<void> unblockUser(int userId) async {
    await _apiClient.delete(AppConstants.blockUserEndpoint(userId));
  }

  Future<List<int>> getBlockedUserIds() async {
    final json = await _apiClient.get(AppConstants.blockedUsersEndpoint);
    final rows = json['blocked'] as List<dynamic>? ?? const [];
    return rows
        .whereType<Map>()
        .map((m) => (m['id'] as num?)?.toInt() ?? 0)
        .where((id) => id > 0)
        .toList();
  }

  // ---- Evidence Photos & Disputes ----

  Future<LoanModel?> uploadHandoverPhoto(int loanId, String filePath) async {
    final json = await _apiClient.multipart(
      'POST',
      AppConstants.loanHandoverPhotoEndpoint(loanId),
      fileField: 'photo',
      filePath: filePath,
    );
    return json['loan'] is Map
        ? LoanModel.fromJson(Map<String, dynamic>.from(json['loan'] as Map))
        : null;
  }

  Future<LoanModel?> uploadReturnPhoto(int loanId, String filePath) async {
    final json = await _apiClient.multipart(
      'POST',
      AppConstants.loanReturnPhotoEndpoint(loanId),
      fileField: 'photo',
      filePath: filePath,
    );
    return json['loan'] is Map
        ? LoanModel.fromJson(Map<String, dynamic>.from(json['loan'] as Map))
        : null;
  }

  Future<List<DisputeModel>> getLoanDisputes(int loanId) async {
    final json = await _apiClient.get(AppConstants.loanDisputesEndpoint(loanId));
    final list = json['disputes'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map>()
        .map((e) => DisputeModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DisputeModel> createDispute(
    int loanId, {
    required String reason,
    String? description,
    String? evidencePhotoPath,
  }) async {
    final json = await _apiClient.multipart(
      'POST',
      AppConstants.loanDisputeEndpoint(loanId),
      fields: {
        'reason': reason,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
      fileField: evidencePhotoPath != null ? 'photo' : null,
      filePath: evidencePhotoPath,
    );
    return DisputeModel.fromJson(
      Map<String, dynamic>.from(json['dispute'] as Map),
    );
  }

  // ---- Wanted Board ----

  Future<List<WantedRequestModel>> getWanted({String? category}) async {
    final json = await _apiClient.get(
      AppConstants.wantedEndpoint,
      query: {if (category != null && category.isNotEmpty) 'category': category},
    );
    final list = json['wanted'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map>()
        .map((e) => WantedRequestModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<WantedRequestModel> createWanted({
    required String title,
    String? category,
    String? notes,
    String? neededFrom,
    String? neededTo,
  }) async {
    final json = await _apiClient.post(
      AppConstants.wantedEndpoint,
      body: {
        'title': title.trim(),
        if (category != null && category.isNotEmpty) 'category': category,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (neededFrom != null && neededFrom.isNotEmpty)
          'needed_from': neededFrom,
        if (neededTo != null && neededTo.isNotEmpty) 'needed_to': neededTo,
      },
    );
    return WantedRequestModel.fromJson(
      Map<String, dynamic>.from(json['wanted'] as Map),
    );
  }

  Future<void> markWantedFulfilled(int id) async {
    await _apiClient.patch(
      '${AppConstants.wantedEndpoint}/$id',
      body: {'status': 'fulfilled'},
    );
  }

  Future<void> deleteWanted(int id) async {
    await _apiClient.delete('${AppConstants.wantedEndpoint}/$id');
  }
}
