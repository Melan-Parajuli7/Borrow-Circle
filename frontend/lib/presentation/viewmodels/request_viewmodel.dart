import '../../data/models/request_model.dart';
import '../../data/repositories/request_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for borrow request management (sent, received, approve, reject, cancel).
///
/// Holds the lists of sent and received requests and delegates data operations
/// to the [RequestRepository].
class RequestViewModel extends BaseViewModel {
  /// Creates a [RequestViewModel] backed by [repository].
  RequestViewModel(this._repository);

  /// Repository used to perform request operations.
  final RequestRepository _repository;

  final List<RequestModel> _sent = [];

  /// Requests sent by the current user.
  List<RequestModel> get sent => _sent;

  final List<RequestModel> _received = [];

  /// Requests received for the current user's items.
  List<RequestModel> get received => _received;

  String? _actionError;

  /// Error from the last request action, if any.
  String? get actionError => _actionError;

  /// Number of pending received requests.
  int get pendingReceived => _received.where((r) => r.isPending).length;

  /// Loads all requests (sent and received).
  Future<void> load() async {
    await runWithLoading(() async {
      final results = await Future.wait([
        _repository.getMy(),
        _repository.getIncoming(),
      ]);
      _sent
        ..clear()
        ..addAll(results[0].data);
      _received
        ..clear()
        ..addAll(results[1].data);
    });
  }

  /// Creates a new borrow request.
  ///
  /// Returns the created [RequestModel] on success, or `null` on failure.
  Future<RequestModel?> createRequest({
    required int itemId,
    required String startDate,
    required String endDate,
    String? message,
  }) async {
    return runWithLoadingValue(() async {
      final created = await _repository.createRequest(
        itemId: itemId,
        startDate: startDate,
        endDate: endDate,
        message: message,
      );
      _sent.insert(0, created);
      return created;
    });
  }

  void _replaceRequest(RequestModel updated) {
    final rIdx = _received.indexWhere((r) => r.id == updated.id);
    if (rIdx != -1) _received[rIdx] = updated;
    final sIdx = _sent.indexWhere((r) => r.id == updated.id);
    if (sIdx != -1) _sent[sIdx] = updated;
  }

  /// Approves a request and updates local state immediately.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> approve(int id) async {
    return runWithLoading(() async {
      final updated = await _repository.approve(id);
      _replaceRequest(updated);
    });
  }

  /// Rejects a request and updates local state immediately.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> reject(int id) async {
    return runWithLoading(() async {
      final updated = await _repository.reject(id);
      _replaceRequest(updated);
    });
  }

  /// Cancels a request and updates local state immediately.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> cancel(int id) async {
    return runWithLoading(() async {
      final updated = await _repository.cancel(id);
      _replaceRequest(updated);
    });
  }

  @override
  void reset() {
    super.reset();
    _sent.clear();
    _received.clear();
    _actionError = null;
  }
}
