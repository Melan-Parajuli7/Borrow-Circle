import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_user.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_users_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Admin users screen: every account, searchable by name/email and
/// filterable by role, with change-role and delete actions. Mirrors the React
/// `/users` page.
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
      context.read<AdminUsersViewModel>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    await context.read<AdminUsersViewModel>().setSearch(_search.text);
    if (!mounted) return;
    await context.read<AdminUsersViewModel>().setRole(_role);
  }

  Future<void> _goPage(int page) async {
    final vm = context.read<AdminUsersViewModel>();
    // page is 1-based from the pager; set the vm's page by reloading at that offset.
    // Simplest: reuse load() on page 1; for other pages jump straight to loadMore loops.
    // Here we reload page 1 then loadMore until we reach `page`.
    await vm.load();
    for (var i = 1; i < page && vm.hasMore; i++) {
      await vm.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminUsersViewModel>();

    return AdminLayout(
      currentRoute: AdminRoutes.users,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Users', showBack: false),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AdminFilterBar(
                  controller: _search,
                  searchLabel: 'Search accounts',
                  search: _search.text,
                  onSearchChanged: (t) => _search.text = t,
                  filterLabel: 'Role',
                  filterValue: _role,
                  filterItems: const [
                    AdminFilterOption(value: 'user', label: 'User'),
                    AdminFilterOption(value: 'admin', label: 'Admin'),
                  ],
                  onFilterChanged: (v) => setState(() => _role = v),
                  onSubmit: _apply,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: vm.isLoading && vm.users.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.users.isEmpty
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: _apply,
                      )
                    : Column(
                        children: [
                          AdminDataTable<AdminUser>(
                            rows: vm.users,
                            loadingMore: vm.isLoadingMore,
                            columns: [
                              AdminDataColumn<AdminUser>(
                                label: 'Name',
                                render: (u) => _CellMain(
                                  context,
                                  u.fullName,
                                  sub: u.email,
                                  onTap: () => Navigator.of(context).pushNamed(
                                    AdminRoutes.userDetail,
                                    arguments: u.id,
                                  ),
                                ),
                              ),
                              AdminDataColumn<AdminUser>(
                                label: 'Role',
                                render: (u) => AdminBadge(status: u.role),
                              ),
                              AdminDataColumn<AdminUser>(
                                label: 'Items',
                                render: (u) => Text(
                                  '${u.itemsCount}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminUser>(
                                label: 'Requests',
                                render: (u) => Text(
                                  '${u.requestsCount}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminUser>(
                                label: 'Loans',
                                render: (u) => Text(
                                  '${u.loansCount}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminUser>(
                                label: 'Joined',
                                render: (u) => Text(
                                  Fmt.day(u.createdAt?.toIso8601String() ?? ''),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminUser>(
                                label: 'Actions',
                                render: (u) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => Navigator.of(context)
                                          .pushNamed(
                                            AdminRoutes.userDetail,
                                            arguments: u.id,
                                          ),
                                      borderRadius: BorderRadius.circular(8),
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Text(
                                          'View',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _Pager(
                            page: vm.page,
                            totalPages: (vm.total / vm.limit).ceil().clamp(1, 1000),
                            total: vm.total,
                            onPageChanged: _goPage,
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

/// Simple previous / next pager for admin list screens.
class _Pager extends StatelessWidget {
  final int page;
  final int totalPages;
  final int total;
  final ValueChanged<int> onPageChanged;

  const _Pager({
    required this.page,
    required this.totalPages,
    required this.total,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          'Page $page of $totalPages  ·  $total accounts',
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(width: 12),
        IconButton(
          onPressed: page > 1 ? () => onPageChanged(page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          onPressed: page < totalPages ? () => onPageChanged(page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}
