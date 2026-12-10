import 'package:flutter/material.dart';

import '../../data/models/conversation_model.dart';
import 'app_widgets.dart';

/// One row in the conversation list: partner, last message preview, time.
///
/// Tapping opens the chat page for this conversation.
/// Uses BorrowCircle card style with rounded corners, border, and conditional background for unread.
class ConversationTile extends StatelessWidget {
  /// Creates a [ConversationTile] for [conversation].
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.currentUid,
    required this.onTap,
  });

  /// The conversation to show.
  final ConversationModel conversation;

  /// Stringified ID of the current user (used to find the partner).
  final String currentUid;

  /// Callback fired when the tile is tapped.
  final VoidCallback onTap;

  /// "hh:mm" for today, otherwise "d/M".
  static String _formatTime(DateTime? time) {
    if (time == null) return '';
    final local = time.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    return '${local.day}/${local.month}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = conversation.otherParticipantName(currentUid);
    final time = _formatTime(conversation.lastMessageAt);
    final hasUnread = conversation.unreadCount > 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        // Unread rows keep the brand tint; read rows sit on the page surface.
        color: hasUnread ? scheme.primaryContainer : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              UserAvatar(name: name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: hasUnread
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      conversation.lastMessage ??
                          conversation.itemTitle ??
                          'No messages yet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasUnread
                            ? scheme.onPrimaryContainer.withValues(alpha: 0.8)
                            : (conversation.hasMessages
                                  ? scheme.onSurfaceVariant
                                  : scheme.primary),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    time,
                    style: TextStyle(
                      color: hasUnread
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  if (hasUnread) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        conversation.unreadCount > 99
                            ? '99+'
                            : '${conversation.unreadCount}',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
