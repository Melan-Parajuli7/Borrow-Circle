import '../../data/models/admin_chat.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin support-chats screens.
///
/// Holds the support conversation list, the messages of the opened thread,
/// and pagination for both. Also carries the admin reply action. Mirrors the
/// `usePagination` behaviour.
class AdminSupportChatsViewModel extends BaseViewModel {
  /// Creates an [AdminSupportChatsViewModel] backed by [repository].
  AdminSupportChatsViewModel(this._repository);

  /// Repository used to read and write support conversations.
  final AdminRepository _repository;

  final List<AdminSupportChat> _chats = [];

  /// The support conversations for the current page.
  List<AdminSupportChat> get chats => _chats;

  int _total = 0;

  /// Total number of support conversations.
  int get total => _total;

  int _page = 1;

  /// Current page (1-based).
  int get page => _page;

  int _limit = 20;

  /// Conversations per page.
  int get limit => _limit;

  /// Whether another page of results is available.
  bool get hasMore => _page * _limit < _total;

  /// Loads the first page of support conversations.
  Future<void> load() async {
    await runWithLoading(() async {
      _page = 1;
      final result = await _repository.getSupportChats(page: 1, limit: _limit);
      _chats
        ..clear()
        ..addAll(result.data);
      _total = result.total;
    });
  }

  /// Loads the next page of support conversations.
  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getSupportChats(
        page: _page + 1,
        limit: _limit,
      );
      _page++;
      _chats.addAll(result.data);
      _total = result.total;
    } catch (_) {
      // Keep what we already have.
    }
    _isBusyMore = false;
    notifyListeners();
  }

  bool _isBusyMore = false;

  /// Whether a background page load is in progress.
  bool get isLoadingMore => _isBusyMore;

  // ---- messages of the opened thread ----

  final List<AdminChatMessage> _messages = [];

  /// The messages of the currently opened conversation.
  List<AdminChatMessage> get messages => _messages;

  int _messageTotal = 0;

  /// Total number of messages in the opened conversation.
  int get messageTotal => _messageTotal;

  int _messagePage = 1;

  /// Current message page (1-based).
  int get messagePage => _messagePage;

  int _messageLimit = 50;

  /// Messages per page.
  int get messageLimit => _messageLimit;

  int _openedId = 0;

  /// ID of the conversation whose messages are loaded, or 0 if none.
  int get openedId => _openedId;

  /// Loads the messages of [conversationId] (and marks the thread as read).
  Future<void> loadMessages(int conversationId) async {
    _openedId = conversationId;
    _messagePage = 1;
    await runWithLoading(() async {
      final result = await _repository.getSupportChatMessages(
        conversationId,
        page: 1,
        limit: _messageLimit,
      );
      _messages
        ..clear()
        ..addAll(result.data);
      _messageTotal = result.total;
    });
  }

  /// Loads the next page of messages of the opened conversation.
  Future<void> loadMoreMessages() async {
    if (isLoading || !_hasMoreMessages) return;
    _isBusyMore = true;
    notifyListeners();
    try {
      final result = await _repository.getSupportChatMessages(
        _openedId,
        page: _messagePage + 1,
        limit: _messageLimit,
      );
      _messagePage++;
      _messages.insertAll(0, result.data);
      _messageTotal = result.total;
    } catch (_) {
      // Keep what we already have.
    }
    _isBusyMore = false;
    notifyListeners();
  }

  /// Whether another page of messages is available.
  bool get _hasMoreMessages =>
      _messagePage * _messageLimit < _messageTotal;

  /// Sends an admin reply to the opened conversation.
  ///
  /// Returns the sent message on success, or `null` on failure.
  Future<AdminChatMessage?> sendMessage(String text) async {
    return runWithLoadingValue(() async {
      final sent = await _repository.sendSupportMessage(_openedId, text.trim());
      _messages.add(sent);
      _messageTotal++;
      return sent;
    });
  }

  @override
  void reset() {
    super.reset();
    _chats.clear();
    _total = 0;
    _page = 1;
    _messages.clear();
    _messageTotal = 0;
    _messagePage = 1;
    _openedId = 0;
    _isBusyMore = false;
  }
}
