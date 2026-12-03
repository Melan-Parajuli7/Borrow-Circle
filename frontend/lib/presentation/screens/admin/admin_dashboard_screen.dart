import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_loan.dart';
import '../../../data/models/admin_item.dart';
import '../../../data/models/admin_request.dart';
import '../../../data/models/admin_stats.dart';
import '../../../data/models/admin_user.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_dashboard_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_stat_card.dart';
import '../../widgets/app_widgets.dart';

/// Admin dashboard: platform counters plus the newest rows of each
/// collection. Mirrors the React `/dashboard` page.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminLayout(
      currentRoute: AdminRoutes.dashboard,
      body: AdminGate(
        child: _DashboardBody(),
      ),
    );
  }
}

class _DashboardBody extends StatefulWidget {
  @override
  State<_DashboardBody> createState() => _DashboardBodyState();
}

class _DashboardBodyState extends State<_DashboardBody> {
  @override
  void initState() {
    super.initState();
    context.read<AdminDashboardViewModel>().load();
  }

  int _crossAxisCount(double width) {
    if (width < 768) return 2;
    if (width < 1024) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminDashboardViewModel>();
    final s = vm.stats;
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.of(context).size.width;

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Dashboard', showBack: false),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s == null ? 'Loading platform overview…' : 'Dashboard',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Platform overview and recent activity',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (vm.isLoading && s == null)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (vm.error != null && s == null)
            Expanded(
              child: ErrorState(
                message: vm.error!,
                onRetry: () => context.read<AdminDashboardViewModel>().load(),
              ),
            )
          else
            Expanded(
              child: _DashboardContent(
                stats: s!,
                newUsers: vm.newUsers,
                newItems: vm.newItems,
                newRequests: vm.newRequests,
                newLoans: vm.newLoans,
                crossAxisCount: _crossAxisCount(width),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  final AdminStats stats;
  final List<AdminUser> newUsers;
  final List<AdminItem> newItems;
  final List<AdminRequest> newRequests;
  final List<AdminLoan> newLoans;
  final int crossAxisCount;

  const _DashboardContent({
    required this.stats,
    required this.newUsers,
    required this.newItems,
    required this.newRequests,
    required this.newLoans,
    required this.crossAxisCount,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.6,
            children: [
              AdminStatCard(
                label: 'Users',
                value: Fmt.count(stats.totalUsers),
                hint: '${stats.totalAdmins} admins',
                icon: Icons.people_outline,
              ),
              AdminStatCard(
                label: 'Items',
                value: Fmt.count(stats.totalItems),
                hint: '${stats.availableItems} available',
                icon: Icons.inventory_2_outlined,
              ),
              AdminStatCard(
                label: 'Active loans',
                value: Fmt.count(stats.activeLoans),
                hint: '${stats.returnedLoans} returned',
                icon: Icons.library_books_outlined,
              ),
              AdminStatCard(
                label: 'Pending requests',
                value: Fmt.count(stats.pendingRequests),
                hint: '${stats.totalRequests} total',
                icon: Icons.request_quote_outlined,
              ),
              AdminStatCard(
                label: 'Reviews',
                value: Fmt.count(stats.totalReviews),
                hint: '${stats.totalMessages} messages sent',
                icon: Icons.rate_review_outlined,
              ),
              AdminStatCard(
                label: 'Support chats',
                value: Fmt.count(stats.supportChats),
                hint: stats.supportUnread > 0
                    ? '${stats.supportUnread} unread'
                    : 'all read',
                icon: Icons.support_agent_outlined,
              ),
            ],
          ),
          const SizedBox(height: 26),
          _RecentCard(
            title: 'Newest users',
            route: AdminRoutes.users,
            rows: newUsers,
            crossAxisCount: crossAxisCount,
            columns: [
              AdminDataColumn<AdminUser>(
                label: 'Name',
                render: (u) => _CellMain(context,u.fullName, sub: u.email),
              ),
              AdminDataColumn<AdminUser>(
                label: 'Role',
                render: (u) => AdminBadge(status: u.role),
              ),
              AdminDataColumn<AdminUser>(
                label: 'Joined',
                render: (u) => Text(
                  Fmt.day(u.createdAt?.toIso8601String() ?? ''),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              AdminDataColumn<AdminUser>(
                label: 'Items',
                render: (u) => Text(
                  '${u.itemsCount}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
            onRowTap: (u) =>
                // ignore: avoid_async_notifier_callbacks
            Navigator.of(context).pushNamed(
              AdminRoutes.userDetail,
              arguments: u.id,
            ),
          ),
          const SizedBox(height: 16),
          _RecentCard(
            title: 'Newest items',
            route: AdminRoutes.items,
            rows: newItems,
            crossAxisCount: crossAxisCount,
            columns: [
              AdminDataColumn<AdminItem>(
                label: 'Title',
                render: (i) => _CellMain(context,i.title, sub: i.category ?? '—'),
              ),
              AdminDataColumn<AdminItem>(
                label: 'Owner',
                render: (i) => Text(i.ownerName, style: const TextStyle(fontSize: 13)),
              ),
              AdminDataColumn<AdminItem>(
                label: 'Status',
                render: (i) => AdminBadge(
                  status: i.isAvailable ? 'available' : 'unavailable',
                ),
              ),
            ],
            onRowTap: (i) => Navigator.of(context).pushNamed(
              AdminRoutes.itemDetail,
              arguments: i.id,
            ),
          ),
          const SizedBox(height: 16),
          _RecentCard(
            title: 'Newest requests',
            route: AdminRoutes.requests,
            rows: newRequests,
            crossAxisCount: crossAxisCount,
            columns: [
              AdminDataColumn<AdminRequest>(
                label: 'Item',
                render: (r) => _CellMain(context,r.itemTitle, sub: r.requesterName),
              ),
              AdminDataColumn<AdminRequest>(
                label: 'Status',
                render: (r) => AdminBadge(status: r.status),
              ),
              AdminDataColumn<AdminRequest>(
                label: 'From',
                render: (r) => Text(
                  Fmt.day(r.startDate),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              AdminDataColumn<AdminRequest>(
                label: 'To',
                render: (r) => Text(
                  Fmt.day(r.endDate),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
            onRowTap: (r) => Navigator.of(context).pushNamed(
              AdminRoutes.requestDetail,
              arguments: r.id,
            ),
          ),
          const SizedBox(height: 16),
          _RecentCard(
            title: 'Newest loans',
            route: AdminRoutes.loans,
            rows: newLoans,
            crossAxisCount: crossAxisCount,
            columns: [
              AdminDataColumn<AdminLoan>(
                label: 'Item',
                render: (l) => _CellMain(context,l.itemTitle, sub: l.borrowerName),
              ),
              AdminDataColumn<AdminLoan>(
                label: 'Owner',
                render: (l) => Text(l.ownerName, style: const TextStyle(fontSize: 13)),
              ),
              AdminDataColumn<AdminLoan>(
                label: 'Stage',
                render: (l) => AdminBadge(status: l.stage),
              ),
            ],
            onRowTap: (l) => Navigator.of(context).pushNamed(
              AdminRoutes.loanDetail,
              arguments: l.id,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Label + View all" card with a small table inside.
class _RecentCard<T> extends StatelessWidget {
  final String title;
  final String route;
  final List<T> rows;
  final int crossAxisCount;
  final List<AdminDataColumn<T>> columns;
  final void Function(T row) onRowTap;

  const _RecentCard({
    required this.title,
    required this.route,
    required this.rows,
    required this.crossAxisCount,
    required this.columns,
    required this.onRowTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => Navigator.of(context).pushNamed(route),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      'View all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: 230,
              maxWidth: 180 * crossAxisCount + 120,
            ),
            child: AdminDataTable<T>(
              rows: rows,
              columns: columns,
              emptyMessage: 'No records yet.',
              onRowTap: onRowTap,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _CellMain(BuildContext context, String title, {String? sub}) {
  final scheme = Theme.of(context).colorScheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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
  );
}
