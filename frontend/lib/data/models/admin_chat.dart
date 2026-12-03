import 'json_helpers.dart';

/// A support conversation listed on the admin support-chats screen.
///
/// Only threads where at least one participant is an admin appear here —
/// private user-to-user chats are never listed. Keys follow the backend's
/// snake_case JSON.
class AdminSupportChat {
  /// Unique identifier of the conversation.
  final int id;

  /// Loan tied to the thread, if any.
  final int? loanId;

  /// Item tied to the thread, if any.
  final int? itemId;

  /// The user on the other side of the thread.
  final int participantId;

  /// Display name of the user.
  final String participantName;

  /// Avatar file name of the user, if any.
  final String? participantAvatar;

  /// Text of the most recent message, if any.
  final String? lastMessage;

  /// When the most recent message / activity happened, if any.
  final DateTime? lastMessageAt;

  /// Unread messages sent by the user (the admin's badge).
  final int unreadCount;

  /// Timestamp when the conversation was created.
  final DateTime? createdAt;

  /// Creates an [AdminSupportChat] with the given properties.
  const AdminSupportChat({
    required this.id,
    this.loanId,
    this.itemId,
    required this.participantId,
    required this.participantName,
    this.participantAvatar,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.createdAt,
  });

  /// Creates an [AdminSupportChat] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `loan_id`, `item_id`, `participant_id`,
  /// `participant_name`, `participant_avatar`, `last_message`,
  /// `last_message_at`, `unread_count`, `created_at`.
  factory AdminSupportChat.fromJson(Map<String, dynamic> j) =>
      AdminSupportChat(
    id: (j['id'] as num).toInt(),
    loanId: (j['loan_id'] as num?)?.toInt(),
    itemId: (j['item_id'] as num?)?.toInt(),
    participantId: (j['participant_id'] as num).toInt(),
    participantName: j['participant_name'] as String? ?? '',
    participantAvatar: j['participant_avatar'] as String?,
    lastMessage: j['last_message'] as String?,
    lastMessageAt: DateTime.tryParse('${j['last_message_at']}'),
    unreadCount: (j['unread_count'] as num?)?.toInt() ?? 0,
    createdAt: DateTime.tryParse('${j['created_at']}'),
  );

  /// Converts this [AdminSupportChat] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'loan_id': loanId,
    'item_id': itemId,
    'participant_id': participantId,
    'participant_name': participantName,
    'participant_avatar': participantAvatar,
    'last_message': lastMessage,
    'last_message_at': lastMessageAt?.toIso8601String(),
    'unread_count': unreadCount,
    'created_at': createdAt?.toIso8601String(),
  };
}

/// One message inside a support conversation.
class AdminChatMessage {
  /// Unique identifier of the message.
  final int id;

  /// Conversation the message belongs to.
  final int conversationId;

  /// User who sent the message.
  final int senderId;

  /// Message text.
  final String text;

  /// Whether the message has been read by the recipient.
  final bool isRead;

  /// When the message was sent.
  final DateTime createdAt;

  /// Display name of the sender.
  final String senderName;

  /// Avatar file name of the sender, if any.
  final String? senderAvatar;

  /// Creates an [AdminChatMessage] with the given properties.
  const AdminChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    this.isRead = false,
    required this.createdAt,
    required this.senderName,
    this.senderAvatar,
  });

  /// Whether the message was sent by the admin viewing the thread.
  bool isMe(int adminId) => senderId == adminId;

  /// Creates an [AdminChatMessage] from a JSON map as returned by the API.
  ///
  /// Expects keys: `id`, `conversation_id`, `sender_id`, `text`, `is_read`,
  /// `created_at`, `sender_name`, `sender_avatar`.
  factory AdminChatMessage.fromJson(Map<String, dynamic> j) => AdminChatMessage(
    id: (j['id'] as num).toInt(),
    conversationId: (j['conversation_id'] as num).toInt(),
    senderId: (j['sender_id'] as num).toInt(),
    text: j['text'] as String? ?? '',
    isRead: parseBool(j['is_read']),
    createdAt: DateTime.tryParse('${j['created_at']}') ?? DateTime.now(),
    senderName: j['sender_name'] as String? ?? '',
    senderAvatar: j['sender_avatar'] as String?,
  );

  /// Converts this [AdminChatMessage] into a JSON map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'conversation_id': conversationId,
    'sender_id': senderId,
    'text': text,
    'is_read': isRead,
    'created_at': createdAt.toIso8601String(),
    'sender_name': senderName,
    'sender_avatar': senderAvatar,
  };
}
