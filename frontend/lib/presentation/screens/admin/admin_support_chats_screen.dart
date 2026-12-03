import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/admin_chat.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_support_chats_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Admin support-chats screen: the support conversations (threads where an
/// admin takes part), with unread badges.
class AdminSupportChatsScreen extends StatefulWidget {
  const AdminSupportChatsScreen({super.key});

  @override
  State<AdminSupportChatsScreen> createState() =>
      _AdminSupportChatsScreenState();
}

class _AdminSupportChatsScreenState extends State<AdminSupportChatsScreen> {
  final _search = TextEditingController();
  String _filter = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminSupportChatsViewModel>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _apply() {
    setState(() => _filter = _search.text.trim());
  }

  void _clear() {
    setState(() {
      _search.clear();
      _filter = '';
    });
  }

  void _openChat(AdminSupportChat c) {
    Navigator.of(context)
        .pushNamed(AdminRoutes.supportChatDetail, arguments: c.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminSupportChatsViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    final term = _filter.toLowerCase();
    final shown = vm.chats.where((c) {
      final name = c.participantName.toLowerCase();
      final last = (c.lastMessage ?? '').toLowerCase();
      return term.isEmpty || name.contains(term) || last.contains(term);
    }).toList();

    return AdminLayout(
      currentRoute: AdminRoutes.supportChats,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: 'Support chats',
                subtitle: 'Respond to user support inquiries and loan issues',
                badge: vm.total > 0
                    ? AdminBadge(
                        status: 'user',
                        textOverride: '${Fmt.count(vm.total)} threads',
                      )
                    : null,
                trailing: AdminRefreshButton(
                  loading: vm.isLoading,
                  onPressed: vm.load,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pad, 18, pad, 20),
                  child: Column(
                    children: [
                      AdminFilterBar(
                        controller: _search,
                        searchLabel: 'Search by user or message…',
                        search: _search.text,
                        onSearchChanged: (t) =>
                            setState(() => _filter = t.trim()),
                        hasActiveFilters: _filter.isNotEmpty,
                        onClear: _clear,
                        onSubmit: _apply,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: vm.isLoading && vm.chats.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : vm.error != null && vm.chats.isEmpty
                            ? ErrorState(message: vm.error!, onRetry: vm.load)
                            : AdminDataTable<AdminSupportChat>(
                                rows: shown,
                                loadingMore: vm.isLoadingMore,
                                emptyMessage: _filter.isNotEmpty
                                    ? 'No conversations match "$_filter".'
                                    : 'No support conversations yet.',
                                onRowTap: _openChat,
                                minWidth: 620,
                                columns: [
                                  AdminDataColumn<AdminSupportChat>(
                                    label: 'Conversation',
                                    flex: 4,
                                    render: (c) => AdminCellMain(
                                      title: c.participantName,
                                      sub: c.lastMessage ?? 'No messages yet',
                                      leading: AdminMiniAvatar(
                                        name: c.participantName,
                                      ),
                                      onTap: () => _openChat(c),
                                    ),
                                  ),
                                  AdminDataColumn<AdminSupportChat>(
                                    label: 'Status',
                                    flex: 2,
                                    render: (c) => AdminBadge(
                                      status:
                                          c.unreadCount > 0 ? 'unread' : 'read',
                                      textOverride: c.unreadCount > 0
                                          ? '${c.unreadCount} unread'
                                          : 'Read',
                                      showDot: c.unreadCount > 0,
                                    ),
                                  ),
                                  AdminDataColumn<AdminSupportChat>(
                                    label: 'Activity',
                                    flex: 2,
                                    render: (c) => Text(
                                      Fmt.ago(c.lastMessageAt ?? c.createdAt),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminSupportChat>(
                                    label: 'Actions',
                                    flex: 2,
                                    alignment: Alignment.centerRight,
                                    render: (c) => AdminRowActionButton(
                                      label: 'Open',
                                      icon: Icons.chat_bubble_outline_rounded,
                                      filled: c.unreadCount > 0,
                                      onTap: () => _openChat(c),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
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
