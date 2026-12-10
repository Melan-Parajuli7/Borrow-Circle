import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Message input field with a send button.
///
/// Calls [onSend] with the trimmed, non-empty text when the user sends.
/// Keeps the text in the field if the send request fails.
/// Enter (physical / hardware keyboard) sends too, like the desktop messengers;
/// Shift+Enter still starts a new line. Uses BorrowCircle filled input style
/// with rounded corners.
class ChatInputField extends StatefulWidget {
  /// Creates a [ChatInputField] that notifies [onSend] of sent messages.
  const ChatInputField({super.key, required this.onSend});

  /// Fired with the message text the user just sent.
  final Future<bool> Function(String) onSend;

  @override
  State<ChatInputField> createState() => _ChatInputFieldState();
}

class _ChatInputFieldState extends State<ChatInputField> {
  final _controller = TextEditingController();
  final _inputFocus = FocusNode();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final sent = await widget.onSend(text);
      if (sent && mounted) _controller.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          border: Border(top: BorderSide(color: scheme.outline)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              // Enter sends from a physical keyboard; the key is consumed here
              // so the field does not also add a newline. Shift+Enter is left
              // to the TextField for multi-line messages.
              child: Focus(
                focusNode: _inputFocus,
                onKeyEvent: (node, event) {
                  if (event is! KeyDownEvent) {
                    return KeyEventResult.ignored;
                  }
                  final shiftPressed =
                      HardwareKeyboard.instance.isShiftPressed;
                  if (event.logicalKey == LogicalKeyboardKey.enter &&
                      !shiftPressed) {
                    _send();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: TextField(
                  controller: _controller,
                  enabled: !_sending,
                  maxLength: 5000,
                  maxLines: null,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: TextStyle(fontSize: 15, color: scheme.onSurface),
                  cursorColor: scheme.primary,
                  decoration: InputDecoration(
                    hintText: 'Message',
                    counterText: '',
                    filled: true,
                    fillColor: scheme.surfaceContainer,
                    hintStyle: TextStyle(color: scheme.onSurfaceVariant),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: scheme.primary, width: 2),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(24),
              ),
              child: IconButton(
                icon: _sending
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onPrimary,
                        ),
                      )
                    : Icon(Icons.send, color: scheme.onPrimary, size: 20),
                onPressed: _sending ? null : _send,
                tooltip: 'Send',
                padding: const EdgeInsets.all(10),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
