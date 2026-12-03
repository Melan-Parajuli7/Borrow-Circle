import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_chat.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_support_chats_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Admin support-chats screen: the support conversations (threads where an
/// admin takes part), with unread badges. Mirrors the React `/support-chats`
/// page.
class AdminSupportChatsScreen extends StatefulWidget {
  const AdminSupportChatsScreen({super.key});

  @override
  State<AdminSupportChatsScreen> createState() => _AdminSupportChatsScreenState();
}

class _AdminSupportChatsScreenState extends State<AdminSupportChatsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminSupportChatsViewModel>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminSupportChatsViewModel>();
    final scheme = Theme.of(context).colorScheme;

    return AdminLayout(
      currentRoute: AdminRoutes.supportChats,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Support chats', showBack: false),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${vm.total} conversations',
                      style: TextStyle(
                        fontSize: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: vm.isLoading && vm.chats.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.chats.isEmpty
                    ? ErrorState(message: vm.error!, onRetry: vm.load)
                    : AdminDataTable<AdminSupportChat>(
                        rows: vm.chats,
                        loadingMore: vm.isLoadingMore,
                        columns: [
                          AdminDataColumn<AdminSupportChat>(
                            label: 'User',
                            render: (c) => _CellMain(
                              context,
                              c.participantName,
                              sub: c.lastMessage,
                              onTap: () => Navigator.of(context)
                                  .pushNamed(
                                    AdminRoutes.supportChatDetail,
                                    arguments: c.id,
                                  ),
                            ),
                          ),
                          AdminDataColumn<AdminSupportChat>(
                            label: 'Unread',
                            render: (c) => c.unreadCount > 0
                                ? AdminBadge(status: 'pending')
                                : const Text(
                                    '—',
                                    style: TextStyle(fontSize: 13),
                                  ),
                          ),
                          AdminDataColumn<AdminSupportChat>(
                            label: 'Activity',
                            render: (c) => Text(
                              Fmt.ago(c.lastMessageAt ?? c.createdAt),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          AdminDataColumn<AdminSupportChat>(
                            label: 'Actions',
                            render: (c) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () => Navigator.of(context)
                                      .pushNamed(
                                        AdminRoutes.supportChatDetail,
                                        arguments: c.id,
                                      ),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: Text(
                                      'Open',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                              ],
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
}

Widget _CellMain(BuildContext context, String title, {String? sub, VoidCallback? onTap}) {
  final scheme = Theme.of(context).colorScheme;
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: onTap != null ? AppColors.primary : scheme.onSurface,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        if (sub != null && sub.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ],
    ),
  );
}
