import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_users_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one account: role change and delete actions.
class AdminUserDetailScreen extends StatelessWidget {
  const AdminUserDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as int;
    return AdminLayout(
      currentRoute: AdminRoutes.users,
      body: AdminGate(child: _UserDetailBody(id: id)),
    );
  }
}

class _UserDetailBody extends StatefulWidget {
  final int id;
  const _UserDetailBody({required this.id});

  @override
  State<_UserDetailBody> createState() => _UserDetailBodyState();
}

class _UserDetailBodyState extends State<_UserDetailBody> {
  String? _newRole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminUsersViewModel>().loadUser(widget.id);
    });
  }

  Future<void> _updateRole() async {
    final user = context.read<AdminUsersViewModel>().selectedUser;
    if (user == null) return;
    final role = _newRole ?? user.role;
    final ok = await context
        .read<AdminUsersViewModel>()
        .changeRole(user.id, role);
    if (!mounted) return;
    if (ok) {
      setState(() => _newRole = null);
      showSnack(context, 'Role updated');
    } else {
      showSnack(
        context,
        context.read<AdminUsersViewModel>().error ?? 'Failed to update role',
        isError: true,
      );
    }
  }

  Future<void> _delete() async {
    final user = context.read<AdminUsersViewModel>().selectedUser;
    if (user == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete user?'),
        content: Text(
          'Deleting "${user.fullName}" removes their account and all of their '
          'items, requests, loans and reviews. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final success =
        await context.read<AdminUsersViewModel>().removeUser(user.id);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AdminRoutes.users,
        (route) => false,
      );
    } else {
      showSnack(
        context,
        context.read<AdminUsersViewModel>().error ?? 'Failed to delete user',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminUsersViewModel>();
    final user = vm.selectedUser;
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return SafeArea(
      child: Column(
        children: [
          AdminPageHeader(
            title: user == null
                ? 'Account'
                : (user.fullName.isEmpty ? 'User #${user.id}' : user.fullName),
            subtitle: user == null ? 'Loading profile…' : '#${user.id} · ${user.email}',
            showBack: true,
            badge: user != null ? AdminBadge(status: user.role, showDot: true) : null,
            trailing: AdminRefreshButton(
              loading: vm.isLoading,
              onPressed: () => vm.loadUser(widget.id),
            ),
          ),
          Expanded(
            child: user == null
                ? (vm.error != null
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: () => vm.loadUser(widget.id),
                      )
                    : const Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 20, pad, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _UserSummaryBanner(user: user),
                            const SizedBox(height: 18),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final twoCol = constraints.maxWidth >= 760;
                                final detailsCard = AdminDetailCard(
                                  title: 'Account details',
                                  icon: Icons.badge_outlined,
                                  rows: [
                                    AdminDetailRow(
                                      label: 'Full name',
                                      value: Text(
                                        user.fullName.isEmpty
                                            ? '—'
                                            : user.fullName,
                                      ),
                                    ),
                                    AdminDetailRow(
                                      label: 'Email',
                                      value: Text(user.email),
                                    ),
                                    AdminDetailRow(
                                      label: 'Role',
                                      value: AdminBadge(
                                        status: user.role,
                                        showDot: true,
                                      ),
                                    ),
                                    AdminDetailRow(
                                      label: 'Joined',
                                      value: Text(
                                        Fmt.day(
                                          user.createdAt?.toIso8601String() ?? '',
                                        ),
                                      ),
                                    ),
                                  ],
                                );

                                final roleAndDanger = Column(
                                  children: [
                                    _ActionPanel(
                                      title: 'Permissions & role',
                                      icon: Icons.admin_panel_settings_outlined,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          DropdownButtonFormField<String>(
                                            initialValue: _newRole ?? user.role,
                                            items: const [
                                              DropdownMenuItem(
                                                value: 'user',
                                                child: Text('Standard user'),
                                              ),
                                              DropdownMenuItem(
                                                value: 'admin',
                                                child: Text('Administrator'),
                                              ),
                                            ],
                                            onChanged: (v) =>
                                                setState(() => _newRole = v),
                                            decoration: InputDecoration(
                                              labelText: 'Account role',
                                              helperText:
                                                  'Takes effect on the user’s next login.',
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 12,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          SizedBox(
                                            height: 46,
                                            child: FilledButton.icon(
                                              onPressed: vm.isLoading
                                                  ? null
                                                  : _updateRole,
                                              style: FilledButton.styleFrom(
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.save_outlined,
                                                size: 18,
                                              ),
                                              label: const Text('Update role'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _DangerPanel(
                                      title: 'Danger zone',
                                      description:
                                          'Permanently deletes this account and all associated items, requests, loans, and reviews.',
                                      buttonLabel: 'Delete account',
                                      loading: vm.isLoading,
                                      onPressed: _delete,
                                      scheme: scheme,
                                    ),
                                  ],
                                );

                                if (twoCol) {
                                  return Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 6, child: detailsCard),
                                      const SizedBox(width: 18),
                                      Expanded(flex: 5, child: roleAndDanger),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    detailsCard,
                                    const SizedBox(height: 16),
                                    roleAndDanger,
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _UserSummaryBanner extends StatelessWidget {
  final dynamic user;
  const _UserSummaryBanner({required this.user});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdminMiniAvatar(name: user.fullName, size: 48),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName.isEmpty ? 'User #${user.id}' : user.fullName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _MiniMetric(label: 'Items', value: '${user.itemsCount}'),
              _MiniMetric(label: 'Requests', value: '${user.requestsCount}'),
              _MiniMetric(label: 'Loans', value: '${user.loansCount}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  const _MiniMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  const _ActionPanel({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Row(
              children: [
                Icon(icon, size: 17, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Divider(color: scheme.outlineVariant, height: 1),
          Padding(padding: const EdgeInsets.all(18), child: child),
        ],
      ),
    );
  }
}

class _DangerPanel extends StatelessWidget {
  final String title;
  final String description;
  final String buttonLabel;
  final bool loading;
  final VoidCallback onPressed;
  final ColorScheme scheme;

  const _DangerPanel({
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.loading,
    required this.onPressed,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: scheme.error),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: scheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: FilledButton.icon(
              onPressed: loading ? null : onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}
