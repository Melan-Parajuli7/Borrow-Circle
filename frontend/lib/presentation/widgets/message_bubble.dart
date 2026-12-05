import 'package:flutter/material.dart';

import '../../data/models/message_model.dart';

/// A single message bubble in the chat page.
///
/// [isMine] chooses the alignment and colour: sent messages use primary color
/// and align right with a tail indicator, received messages use surface color
/// and align left with a tail indicator.
///
/// Sent messages also carry the read receipt: a single muted tick while the
/// message is on its way, and a blue double tick once the other side has read
/// it (`isRead`). Received messages show no ticks — the sender reads those.
class MessageBubble extends StatelessWidget {
  /// Creates a [MessageBubble] for [message].
  const MessageBubble({super.key, required this.message, required this.isMine});

  /// The message to show.
  final MessageModel message;

  /// Whether the local user sent this message.
  final bool isMine;

  static String _formatTime(DateTime time) {
    final local = time.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  /// Colour of the receipt tick on the brand-filled sent bubble.
  ///
  /// The fill flips with the appearance (dark teal in light, bright teal in
  /// dark), so the "read" blue picks the shade that stays legible on both.
  /// An unread tick stays a muted tint of the bubble's own text colour.
  static Color _tickColor(ColorScheme scheme, bool read) {
    if (!read) return scheme.onPrimary.withValues(alpha: 0.65);
    return scheme.brightness == Brightness.dark
        ? Colors.blue.shade700
        : Colors.blue.shade200;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = _formatTime(message.sentAt);
    final screenWidth = MediaQuery.of(context).size.width;
    final maxWidth = screenWidth * 0.75;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isMine ? 60 : 12,
          right: isMine ? 12 : 60,
          top: 4,
          bottom: 4,
        ),
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMine ? scheme.primary : scheme.surfaceContainer,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: isMine ? const Radius.circular(16) : Radius.zero,
            bottomRight: isMine ? Radius.zero : const Radius.circular(16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.text,
              style: TextStyle(
                // isMine sits on the brand fill, so read the text colour from
                // the scheme instead of hardcoding white
                color: isMine ? scheme.onPrimary : scheme.onSurface,
                fontSize: 15,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    color: isMine
                        ? scheme.onPrimary.withValues(alpha: 0.7)
                        : scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                // Receipt tick, sent messages only.
                if (isMine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    message.isRead ? Icons.done_all : Icons.done,
                    size: 15,
                    color: _tickColor(scheme, message.isRead),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
