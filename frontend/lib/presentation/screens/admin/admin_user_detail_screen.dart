import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_users_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one account: role change and delete actions. Mirrors the React
/// `/users/:id` page.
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
    context.read<AdminUsersViewModel>().loadUser(widget.id);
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
      _newRole = null;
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

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Account', showBack: true),
          Expanded(
            child: user == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName.isEmpty
                              ? 'User ${user.id}'
                              : user.fullName,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '#${user.id}  ·  ${user.email}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Email',
                              value: Text(
                                user.email,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Role',
                              value: AdminBadge(status: user.role),
                            ),
                            AdminDetailRow(
                              label: 'Items',
                              value: Text(
                                '${user.itemsCount}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Requests',
                              value: Text(
                                '${user.requestsCount}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Loans',
                              value: Text(
                                '${user.loansCount}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Joined',
                              value: Text(
                                Fmt.day(user.createdAt?.toIso8601String() ?? ''),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Change role',
                              value: DropdownButtonFormField<String>(
                                value: _newRole ?? user.role,
                                items: const [
                                  DropdownMenuItem(
                                    value: 'user',
                                    child: Text('User'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'admin',
                                    child: Text('Administrator'),
                                  ),
                                ],
                                onChanged: (v) =>
                                    setState(() => _newRole = v),
                                decoration: const InputDecoration(
                                  hintText: 'Select role',
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 14,
                                  ),
                                  isDense: true,
                                ),
                              ),
                              subtitle:
                                  'Takes effect on the user’s next login.',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: PrimaryButton(
                            text: 'Update role',
                            icon: Icons.person,
                            isLoading: vm.isLoading,
                            onPressed: vm.isLoading ? null : _updateRole,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: FilledButton(
                            onPressed: vm.isLoading ? null : _delete,
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.error,
                            ),
                            child: const Text('Delete account'),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
