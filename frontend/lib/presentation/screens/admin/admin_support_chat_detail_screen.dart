import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/admin_chat.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_support_chats_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/chat_input_field.dart';

/// Detail of one support conversation: the message thread plus an admin
/// reply composer.
class AdminSupportChatDetailScreen extends StatefulWidget {
  const AdminSupportChatDetailScreen({super.key});

  @override
  State<AdminSupportChatDetailScreen> createState() =>
      _AdminSupportChatDetailScreenState();
}

class _AdminSupportChatDetailScreenState
    extends State<AdminSupportChatDetailScreen> {
  final _scroll = ScrollController();
  var _renderedMessageCount = -1;
  bool _loadedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadedOnce) return;
    _loadedOnce = true;
    final id = _chatId;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminSupportChatsViewModel>().loadMessages(id);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int? get _adminId => context.read<AuthViewModel>().user?.id;

  int? get _chatId {
    final args = ModalRoute.of(context)?.settings.arguments;
    return args is int ? args : null;
  }

  Future<bool> _send(String text) async {
    final sent = await context.read<AdminSupportChatsViewModel>().sendMessage(
          text,
        );
    if (!mounted) return false;
    if (sent == null) {
      showSnack(
        context,
        context.read<AdminSupportChatsViewModel>().error ?? 'Failed to send',
        isError: true,
      );
      return false;
    }
    return true;
  }

  Future<void> _reload() async {
    final id = _chatId;
    if (id == null) return;
    await context.read<AdminSupportChatsViewModel>().loadMessages(id);
  }

  @override
  Widget build(BuildContext context) {
    final chatId = _chatId;
    if (chatId == null) {
      return AdminLayout(
        currentRoute: AdminRoutes.supportChats,
        body: AdminGate(
          child: SafeArea(
            child: Column(
              children: [
                const AdminPageHeader(
                  title: 'Support chat',
                  subtitle: 'No conversation selected',
                  showBack: true,
                ),
                Expanded(
                  child: EmptyState(
                    icon: Icons.forum_outlined,
                    title: 'Select a support conversation',
                    message:
                        'Open a thread from Support chats to view messages.',
                    action: FilledButton(
                      onPressed: () => Navigator.of(context)
                          .pushReplacementNamed(AdminRoutes.supportChats),
                      child: const Text('Go to Support chats'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final vm = context.watch<AdminSupportChatsViewModel>();
    final chat = vm.chats.where((c) => c.id == chatId).firstOrNull;
    if (_renderedMessageCount != vm.messages.length) {
      _renderedMessageCount = vm.messages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    }
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return AdminLayout(
      currentRoute: AdminRoutes.supportChats,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: chat == null ? 'Support chat' : chat.participantName,
                subtitle: chat == null
                    ? 'Conversation #$chatId'
                    : (chat.loanId != null
                        ? 'Support thread · Loan #${chat.loanId}'
                        : 'Support thread #${chat.id}'),
                showBack: true,
                badge: chat != null
                    ? AdminBadge(
                        status: chat.unreadCount > 0 ? 'unread' : 'read',
                        textOverride: chat.unreadCount > 0
                            ? '${chat.unreadCount} unread'
                            : 'Active',
                      )
                    : null,
                trailing: AdminRefreshButton(
                  loading: vm.isLoading,
                  onPressed: _reload,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          border: Border.all(color: scheme.outlineVariant),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            if (chat != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainer.withValues(
                                    alpha: 0.5,
                                  ),
                                  border: Border(
                                    bottom: BorderSide(
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    AdminMiniAvatar(
                                      name: chat.participantName,
                                      size: 32,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        chat.participantName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: scheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${vm.messageTotal} messages',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: vm.isLoading && vm.messages.isEmpty
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : vm.error != null && vm.messages.isEmpty
                                  ? ErrorState(
                                      message: vm.error!,
                                      onRetry: _reload,
                                    )
                                  : vm.messages.isEmpty
                                  ? const Center(
                                      child: EmptyState(
                                        icon: Icons.forum_outlined,
                                        title: 'No messages yet',
                                        message:
                                            'Send a reply to start the conversation.',
                                      ),
                                    )
                                  : ListView.builder(
                                      controller: _scroll,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      itemCount: vm.messages.length,
                                      itemBuilder: (context, i) => _MessageBubble(
                                        message: vm.messages[i],
                                        adminId: _adminId,
                                      ),
                                    ),
                            ),
                            ChatInputField(onSend: _send),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    for (final e in this) {
      return e;
    }
    return null;
  }
}

/// One message bubble: outgoing (right, brand colour) for the admin,
/// incoming (left) for the user.
class _MessageBubble extends StatelessWidget {
  final AdminChatMessage message;
  final int? adminId;

  const _MessageBubble({required this.message, required this.adminId});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final me = message.isMe(adminId ?? -1);
    final incoming = !me;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Column(
        crossAxisAlignment:
            incoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              message.senderName,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: me ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
          Align(
            alignment: me ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: me ? scheme.primary : scheme.surfaceContainer,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(14),
                    topRight: const Radius.circular(14),
                    bottomLeft:
                        me ? const Radius.circular(14) : const Radius.circular(4),
                    bottomRight: incoming
                        ? const Radius.circular(14)
                        : const Radius.circular(4),
                  ),
                ),
                child: Text(
                  message.text,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: me ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              Fmt.ago(message.createdAt),
              style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
