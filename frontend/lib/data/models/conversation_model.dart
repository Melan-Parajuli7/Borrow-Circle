import '../../presentation/utils/format.dart';

/// A conversation returned by the BorrowCircle chat API.
class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.participantId,
    required this.participantName,
    this.participantAvatar,
    this.participantRole,
    this.loanId,
    this.itemId,
    this.itemTitle,
    this.type,
    this.canSend = true,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
  });

  final int id;
  final int participantId;
  final String participantName;
  final String? participantAvatar;
  final String? participantRole;
  final int? loanId;
  final int? itemId;
  final String? itemTitle;
  final String? type;
  final bool canSend;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;

  /// Whether this is an admin-user conversation (always open anytime).
  bool get isAdminChat =>
      type == 'admin' ||
      participantRole == 'admin' ||
      (loanId == null && itemId == null);

  String otherParticipantId(String currentUid) => participantId.toString();

  String otherParticipantName(String currentUid) => participantName;

  bool get hasMessages => lastMessage != null;

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    dynamic field(String camelCase, String snakeCase) =>
        json[camelCase] ?? json[snakeCase];
    int number(dynamic value) =>
        value is num ? value.toInt() : int.parse(value.toString());

    final rawCanSend = field('canSend', 'can_send');
    return ConversationModel(
      id: number(json['id']),
      participantId: number(field('participantId', 'participant_id')),
      participantName:
          field('participantName', 'participant_name') as String? ??
          'BorrowCircle user',
      participantAvatar:
          field('participantAvatar', 'participant_avatar') as String?,
      participantRole:
          field('participantRole', 'participant_role') as String?,
      loanId: field('loanId', 'loan_id') == null
          ? null
          : number(field('loanId', 'loan_id')),
      itemId: field('itemId', 'item_id') == null
          ? null
          : number(field('itemId', 'item_id')),
      itemTitle: field('itemTitle', 'item_title') as String?,
      type: json['type'] as String?,
      canSend: rawCanSend == null
          ? true
          : (rawCanSend == true || rawCanSend == 1),
      lastMessage: field('lastMessage', 'last_message') as String?,
      lastMessageAt: Fmt.parseDateTime(
        field('lastMessageAt', 'last_message_at'),
      ),
      unreadCount: field('unreadCount', 'unread_count') == null
          ? 0
          : number(field('unreadCount', 'unread_count')),
    );
  }
}
