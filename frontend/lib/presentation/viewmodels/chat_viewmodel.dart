import 'dart:async';

import '../../core/network/app_exception.dart';
import '../../data/models/message_model.dart';
import '../../data/services/chat_service.dart';
import 'base_viewmodel.dart';

/// ViewModel for a single conversation.
class ChatViewModel extends BaseViewModel {
  ChatViewModel({
    required this.chatService,
    required this.conversationId,
    required this.currentUid,
    required this.otherUid,
    this.otherName = '',
  });

  final ChatService chatService;
  final int conversationId;
  final String currentUid;
  final String otherUid;
  final String otherName;

  final List<MessageModel> _messages = [];
  List<MessageModel> get messages => _messages;

  String get partnerDisplayName => otherName.isNotEmpty ? otherName : otherUid;

  Timer? _refreshTimer;
  StreamSubscription<List<MessageModel>>? _sseSub;
  bool _isRefreshing = false;
  bool _disposed = false;

  Future<void> load() async {
    setBusy(true);
    await refresh();
    _startStream();
  }

  void _startStream() {
    if (_disposed) return;
    _sseSub?.cancel();
    _refreshTimer?.cancel();
    final lastId = _messages.isEmpty ? 0 : _messages.last.id;
    try {
      _sseSub = chatService
          .streamMessages(conversationId, afterId: lastId)
          .listen(
            (incoming) {
              if (_disposed || incoming.isEmpty) return;
              for (final msg in incoming) {
                if (!_messages.any((m) => m.id == msg.id)) {
                  _messages.add(msg);
                }
              }
              notifyListeners();
              if (incoming.any((m) => !m.isRead && !m.isSentBy(currentUid))) {
                chatService.markRead(conversationId).catchError((_) {});
              }
            },
            onDone: () {
              // Cloud Workers SSE closes cleanly after ~20s: reconnect automatically.
              if (!_disposed) {
                _refreshTimer = Timer(const Duration(seconds: 1), _startStream);
              }
            },
            onError: (_) {
              // Fall back cleanly to periodic polling if streaming isn't supported.
              if (!_disposed) {
                _refreshTimer = Timer.periodic(
                  const Duration(seconds: 5),
                  (_) => refresh(),
                );
              }
            },
            cancelOnError: true,
          );
    } catch (_) {
      _refreshTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => refresh(),
      );
    }
  }

  Future<void> refresh() async {
    if (_isRefreshing || _disposed) return;
    _isRefreshing = true;
    try {
      final messages = await chatService.messages(conversationId);
      if (_disposed) return;
      _messages
        ..clear()
        ..addAll(messages);
      if (_messages.any(
        (message) => !message.isRead && !message.isSentBy(currentUid),
      )) {
        try {
          await chatService.markRead(conversationId);
        } catch (_) {
          // Marking read is best-effort and should not block displaying messages.
        }
      }
      if (!_disposed) setBusy(false);
    } catch (error) {
      if (!_disposed) setError(AppException.friendly(error));
    } finally {
      _isRefreshing = false;
    }
  }

  Future<bool> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _disposed) return false;
    setBusy(true);
    try {
      final message = await chatService.sendMessage(conversationId, trimmed);
      if (_disposed) return false;
      _messages.add(message);
      setBusy(false);
      return true;
    } catch (error) {
      if (!_disposed) setError(AppException.friendly(error));
      return false;
    }
  }

  Future<void> markRead() => chatService.markRead(conversationId);

  @override
  void dispose() {
    _disposed = true;
    _sseSub?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }
}
