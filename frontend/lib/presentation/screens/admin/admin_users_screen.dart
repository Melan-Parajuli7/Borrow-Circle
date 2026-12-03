import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/admin_user.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_users_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Admin users screen: every account, searchable by name/email and
/// filterable by role.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _search = TextEditingController();
  String? _role;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = context.read<AdminUsersViewModel>();
      _search.text = vm.search;
      _role = vm.role;
      vm.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final vm = context.read<AdminUsersViewModel>();
    await vm.setSearch(_search.text);
    if (!mounted) return;
    await vm.setRole(_role);
  }

  Future<void> _clear() async {
    setState(() {
      _search.clear();
      _role = null;
    });
    await _apply();
  }

  void _openDetail(AdminUser u) {
    Navigator.of(context).pushNamed(AdminRoutes.userDetail, arguments: u.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminUsersViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return AdminLayout(
      currentRoute: AdminRoutes.users,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: 'Users',
                subtitle: 'Manage registered accounts and administrator roles',
                badge: vm.total > 0
                    ? AdminBadge(
                        status: 'user',
                        textOverride: '${Fmt.count(vm.total)} accounts',
                      )
                    : null,
                trailing: AdminRefreshButton(
                  loading: vm.isLoading,
                  onPressed: () => vm.goToPage(vm.page),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pad, 18, pad, 20),
                  child: Column(
                    children: [
                      AdminFilterBar(
                        controller: _search,
                        searchLabel: 'Search by name or email…',
                        search: _search.text,
                        onSearchChanged: (_) {},
                        filterLabel: 'Role',
                        filterValue: _role,
                        filterItems: const [
                          AdminFilterOption(value: 'user', label: 'User'),
                          AdminFilterOption(value: 'admin', label: 'Admin'),
                        ],
                        onFilterChanged: (v) {
                          setState(() => _role = v);
                          _apply();
                        },
                        hasActiveFilters: vm.hasActiveFilters,
                        onClear: _clear,
                        onSubmit: _apply,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: vm.isLoading && vm.users.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : vm.error != null && vm.users.isEmpty
                            ? ErrorState(message: vm.error!, onRetry: _apply)
                            : AdminDataTable<AdminUser>(
                                rows: vm.users,
                                loadingMore: vm.isLoading,
                                emptyMessage: 'No accounts match your filters.',
                                onRowTap: _openDetail,
                                columns: [
                                  AdminDataColumn<AdminUser>(
                                    label: 'Account',
                                    flex: 3,
                                    render: (u) => AdminCellMain(
                                      title: u.fullName,
                                      sub: u.email,
                                      leading: AdminMiniAvatar(name: u.fullName),
                                      onTap: () => _openDetail(u),
                                    ),
                                  ),
                                  AdminDataColumn<AdminUser>(
                                    label: 'Role',
                                    flex: 2,
                                    render: (u) => AdminBadge(
                                      status: u.role,
                                      showDot: true,
                                    ),
                                  ),
                                  AdminDataColumn<AdminUser>(
                                    label: 'Items',
                                    flex: 1,
                                    alignment: Alignment.centerRight,
                                    render: (u) => Text(
                                      '${u.itemsCount}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminUser>(
                                    label: 'Requests',
                                    flex: 1,
                                    alignment: Alignment.centerRight,
                                    render: (u) => Text(
                                      '${u.requestsCount}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminUser>(
                                    label: 'Loans',
                                    flex: 1,
                                    alignment: Alignment.centerRight,
                                    render: (u) => Text(
                                      '${u.loansCount}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminUser>(
                                    label: 'Joined',
                                    flex: 2,
                                    render: (u) => Text(
                                      Fmt.day(
                                        u.createdAt?.toIso8601String() ?? '',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminUser>(
                                    label: 'Actions',
                                    flex: 2,
                                    alignment: Alignment.centerRight,
                                    render: (u) => AdminRowActionButton(
                                      label: 'View',
                                      icon: Icons.open_in_new_rounded,
                                      onTap: () => _openDetail(u),
                                    ),
                                  ),
                                ],
                                footer: AdminPager(
                                  page: vm.page,
                                  totalPages: (vm.total / vm.limit)
                                      .ceil()
                                      .clamp(1, 1000),
                                  total: vm.total,
                                  label: 'accounts',
                                  onPageChanged: vm.goToPage,
                                ),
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
