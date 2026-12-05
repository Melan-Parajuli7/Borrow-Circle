import '../../core/network/app_exception.dart';
import '../../data/models/community_models.dart';
import '../../data/models/loan_model.dart';
import '../../data/models/user_model.dart';
import '../../data/services/community_service.dart';
import 'base_viewmodel.dart';

/// ViewModel managing Trust & Safety, Student Verification, Disputes/Photos,
/// and the Campus Wanted Board.
class CommunityViewModel extends BaseViewModel {
  CommunityViewModel(this._service);

  final CommunityService _service;

  final List<WantedRequestModel> _wanted = [];
  List<WantedRequestModel> get wanted => _wanted;

  final Set<int> _blockedUserIds = {};
  Set<int> get blockedUserIds => _blockedUserIds;

  final Map<int, TrustProfile> _trustCache = {};
  TrustProfile? trustFor(int userId) => _trustCache[userId];

  String? _actionError;
  String? get actionError => _actionError;

  Future<void> loadWanted({String? category}) async {
    await runWithLoading(() async {
      final list = await _service.getWanted(category: category);
      _wanted
        ..clear()
        ..addAll(list);
    });
  }

  Future<bool> postWanted({
    required String title,
    String? category,
    String? notes,
    String? neededFrom,
    String? neededTo,
  }) async {
    _actionError = null;
    return runWithLoading(() async {
      final created = await _service.createWanted(
        title: title,
        category: category,
        notes: notes,
        neededFrom: neededFrom,
        neededTo: neededTo,
      );
      _wanted.insert(0, created);
    });
  }

  Future<bool> closeWanted(int id) async {
    try {
      await _service.markWantedFulfilled(id);
      _wanted.removeWhere((w) => w.id == id);
      notifyListeners();
      return true;
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return false;
    }
  }

  Future<TrustProfile?> fetchTrust(int userId) async {
    try {
      final profile = await _service.getUserTrust(userId);
      _trustCache[userId] = profile;
      notifyListeners();
      return profile;
    } catch (_) {
      return _trustCache[userId];
    }
  }

  Future<void> loadBlocked() async {
    try {
      final ids = await _service.getBlockedUserIds();
      _blockedUserIds
        ..clear()
        ..addAll(ids);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> toggleBlock(int userId) async {
    _actionError = null;
    try {
      if (_blockedUserIds.contains(userId)) {
        await _service.unblockUser(userId);
        _blockedUserIds.remove(userId);
      } else {
        await _service.blockUser(userId);
        _blockedUserIds.add(userId);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> reportUser(int userId, String reason, {String? details}) async {
    _actionError = null;
    try {
      await _service.reportUser(userId, reason: reason, details: details);
      return true;
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return false;
    }
  }

  Future<UserModel?> submitStudentId(String filePath) async {
    _actionError = null;
    try {
      return await _service.uploadStudentId(filePath);
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return null;
    }
  }

  Future<LoanModel?> uploadHandoverPhoto(int loanId, String filePath) async {
    _actionError = null;
    try {
      return await _service.uploadHandoverPhoto(loanId, filePath);
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return null;
    }
  }

  Future<LoanModel?> uploadReturnPhoto(int loanId, String filePath) async {
    _actionError = null;
    try {
      return await _service.uploadReturnPhoto(loanId, filePath);
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return null;
    }
  }

  Future<List<DisputeModel>> fetchDisputes(int loanId) async {
    try {
      return await _service.getLoanDisputes(loanId);
    } catch (_) {
      return const [];
    }
  }

  Future<DisputeModel?> submitDispute(
    int loanId, {
    required String reason,
    String? description,
    String? evidencePhotoPath,
  }) async {
    _actionError = null;
    try {
      return await _service.createDispute(
        loanId,
        reason: reason,
        description: description,
        evidencePhotoPath: evidencePhotoPath,
      );
    } catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return null;
    }
  }

  @override
  void reset() {
    super.reset();
    _wanted.clear();
    _blockedUserIds.clear();
    _trustCache.clear();
    _actionError = null;
  }
}
