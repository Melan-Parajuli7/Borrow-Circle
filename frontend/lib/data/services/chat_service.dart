import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

/// HTTP service for conversations and messages.
class ChatService {
  ChatService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<ConversationModel>> conversations({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get(
      AppConstants.myChatsEndpoint,
      query: {'page': page, 'limit': limit},
    );
    final data = response['conversations'] as List<dynamic>? ?? const [];
    return data
        .map(
          (item) => ConversationModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<ConversationModel> startItemConversation({
    required int participantId,
    required int itemId,
    int? requestId,
  }) async {
    final response = await _apiClient.post(
      AppConstants.chatsEndpoint,
      body: {
        'participant_id': participantId,
        'item_id': itemId,
        if (requestId != null) 'request_id': requestId,
      },
    );
    return ConversationModel.fromJson(
      Map<String, dynamic>.from(response['conversation'] as Map),
    );
  }

  Future<ConversationModel> startLoanConversation(int loanId) async {
    final response = await _apiClient.post(
      AppConstants.startLoanChatEndpoint(loanId),
    );
    return ConversationModel.fromJson(
      Map<String, dynamic>.from(response['conversation'] as Map),
    );
  }

  Future<ConversationModel> startAdminConversation() async {
    final response = await _apiClient.post(AppConstants.startAdminChatEndpoint);
    return ConversationModel.fromJson(
      Map<String, dynamic>.from(response['conversation'] as Map),
    );
  }

  Future<List<MessageModel>> messages(
    int conversationId, {
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get(
      AppConstants.chatMessagesEndpoint(conversationId),
      query: {'page': page, 'limit': limit},
    );
    final data = response['messages'] as List<dynamic>? ?? const [];
    return data
        .map(
          (item) =>
              MessageModel.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<MessageModel> sendMessage(int conversationId, String text) async {
    final response = await _apiClient.post(
      AppConstants.chatMessagesEndpoint(conversationId),
      body: {'text': text},
    );
    return MessageModel.fromJson(
      Map<String, dynamic>.from(response['message'] as Map),
    );
  }

  Future<void> markRead(int conversationId) async {
    await _apiClient.patch(AppConstants.chatReadEndpoint(conversationId));
  }

  /// Opens a Server-Sent Events stream of incoming messages after [afterId].
  Stream<List<MessageModel>> streamMessages(
    int conversationId, {
    int afterId = 0,
  }) async* {
    final stream = _apiClient.sseStream(
      AppConstants.chatStreamEndpoint(conversationId),
      query: {'after_id': afterId},
    );
    await for (final payload in stream) {
      if (payload.isEmpty) continue;
      final decoded = jsonDecode(payload);
      if (decoded is List) {
        yield decoded
            .whereType<Map>()
            .map(
              (item) => MessageModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList();
      }
    }
  }
}
