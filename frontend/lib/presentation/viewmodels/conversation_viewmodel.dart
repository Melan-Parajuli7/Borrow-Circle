import 'dart:async';

import '../../core/network/app_exception.dart';
import '../../data/models/conversation_model.dart';
import '../../data/services/chat_service.dart';
import 'base_viewmodel.dart';

/// ViewModel for the user's conversation list and chat entry actions.
class ConversationViewModel extends BaseViewModel {
  ConversationViewModel(this._chatService);

  final ChatService _chatService;
  String? _currentUid;
  String? get currentUid => _currentUid;

  final List<ConversationModel> _conversations = [];
  List<ConversationModel> get conversations => _conversations;

  Timer? _refreshTimer;
  bool _isRefreshing = false;
  bool _disposed = false;

  Future<void> load(String currentUid) async {
    if (_currentUid != currentUid) {
      _refreshTimer?.cancel();
      _conversations.clear();
    }
    _currentUid = currentUid;
    setBusy(true);
    await refresh();
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => refresh(),
    );
  }

  Future<void> refresh() async {
    if (_isRefreshing || _disposed) return;
    _isRefreshing = true;
    try {
      final conversations = await _chatService.conversations();
      if (_disposed) return;
      _conversations
        ..clear()
        ..addAll(conversations);
      setBusy(false);
    } catch (error) {
      if (!_disposed) setError(AppException.friendly(error));
    } finally {
      _isRefreshing = false;
    }
  }

  Future<ConversationModel?> startLoanConversation(int loanId) =>
      _start(() => _chatService.startLoanConversation(loanId));

  Future<ConversationModel?> startItemConversation({
    required int participantId,
    required int itemId,
    int? requestId,
  }) => _start(
    () => _chatService.startItemConversation(
      participantId: participantId,
      itemId: itemId,
      requestId: requestId,
    ),
  );

  Future<ConversationModel?> startAdminConversation() =>
      _start(_chatService.startAdminConversation);

  Future<ConversationModel?> _start(
    Future<ConversationModel> Function() action,
  ) async {
    setBusy(true);
    try {
      final conversation = await action();
      if (_disposed) return conversation;
      final index = _conversations.indexWhere(
        (item) => item.id == conversation.id,
      );
      if (index == -1) {
        _conversations.insert(0, conversation);
      } else {
        _conversations[index] = conversation;
      }
      setBusy(false);
      // Best-effort list sync so a background refresh failure cannot prevent
      // opening the conversation that was already returned.
      unawaited(refresh().catchError((_) {}));
      return conversation;
    } catch (error) {
      if (!_disposed) setError(AppException.friendly(error));
      return null;
    }
  }

  @override
  void reset() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _currentUid = null;
    _conversations.clear();
    super.reset();
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshTimer?.cancel();
    super.dispose();
  }
}
