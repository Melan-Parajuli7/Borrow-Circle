import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_chat.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_support_chats_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one support conversation: the message thread plus an admin
/// reply composer. Mirrors the React `/support-chats/:id` page.
class AdminSupportChatDetailScreen extends StatefulWidget {
  const AdminSupportChatDetailScreen({super.key});

  @override
  State<AdminSupportChatDetailScreen> createState() =>
      _AdminSupportChatDetailScreenState();
}

class _AdminSupportChatDetailScreenState
    extends State<AdminSupportChatDetailScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final id = ModalRoute.of(context)!.settings.arguments as int;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminSupportChatsViewModel>().loadMessages(id);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int? get _adminId =>
      context.read<AuthViewModel>().user?.id;

  int get _chatId =>
      ModalRoute.of(context)!.settings.arguments as int;

  Future<void> _send() async {
    final trimmed = _text.text.trim();
    if (trimmed.isEmpty) return;
    _text.clear();
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
    final ok = await context
        .read<AdminSupportChatsViewModel>()
        .sendMessage(trimmed);
    if (!mounted) return;
    if (ok == null) {
      showSnack(context,
          context.read<AdminSupportChatsViewModel>().error ?? 'Failed to send',
          isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminSupportChatsViewModel>();
    final chat = vm.chats.where((c) => c.id == _chatId).firstOrNull;
    return AdminLayout(
      currentRoute: AdminRoutes.supportChats,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: chat == null ? 'Support chat' : chat.participantName,
                showBack: true,
              ),
              Expanded(
                child: vm.isLoading && vm.messages.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.messages.isEmpty
                    ? ErrorState(message: vm.error!, onRetry: _reload)
                    : ListView.builder(
                        controller: _scroll,
                        itemCount: vm.messages.length,
                        itemBuilder: (context, i) => _MessageBubble(
                          message: vm.messages[i],
                          adminId: _adminId,
                        ),
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _text,
                        label: 'Reply',
                        hint: 'Type a message…',
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 56,
                      child: PrimaryButton(
                        text: 'Send',
                        icon: Icons.send,
                        isLoading: vm.isLoading,
                        onPressed: vm.isLoading ? null : _send,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reload() async {
    final id = _chatId;
    await context.read<AdminSupportChatsViewModel>().loadMessages(id);
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    for (final e in this) return e;
    return null;
  }
}

/// One message bubble: outgoing (right, brand colour) for the admin,
/// incoming (left) for the user.
class _MessageBubble extends StatelessWidget {
  final AdminChatMessage message;
  final int? adminId;

  const _MessageBubble({
    required this.message,
    required this.adminId,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final me = message.isMe(adminId ?? -1);
    final incoming = !me;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: Column(
        crossAxisAlignment:
            incoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Padding(
            padding: EdgeInsets.only(
              left: incoming ? 0 : 60,
              right: incoming ? 60 : 0,
              bottom: 4,
            ),
            child: Text(
              message.senderName,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: me ? AppColors.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
          Align(
            alignment: me ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.7,
              ),
              decoration: BoxDecoration(
                color: me ? AppColors.primary : scheme.surfaceContainer,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(12),
                  topRight: const Radius.circular(12),
                  bottomLeft: me ? const Radius.circular(12) : Radius.zero,
                  bottomRight: incoming ? const Radius.circular(12) : Radius.zero,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(
                  message.text,
                  style: TextStyle(
                    color: me ? Colors.white : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: incoming ? 0 : 60,
              right: incoming ? 60 : 0,
              bottom: 2,
            ),
            child: Text(
              Fmt.ago(message.createdAt),
              style: TextStyle(
                fontSize: 10,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
