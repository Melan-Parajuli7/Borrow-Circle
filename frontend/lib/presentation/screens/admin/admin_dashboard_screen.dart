import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quick_dashboard_shortcut/quick_dashboard_shortcut.dart';

import '../../../data/models/admin_chat.dart';
import '../../../data/models/admin_item.dart';
import '../../../data/models/admin_loan.dart';
import '../../../data/models/admin_request.dart';
import '../../../data/models/admin_review.dart';
import '../../../data/models/admin_stats.dart';
import '../../../data/models/admin_user.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/account_viewmodel.dart';
import '../../viewmodels/admin_dashboard_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/admin/admin_stat_card.dart';
import '../../widgets/app_widgets.dart';

/// Admin dashboard: quick shortcuts, platform KPIs, and newest collection rows.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AdminDashboardViewModel>(
      builder: (context, vm, _) => AdminLayout(
        currentRoute: AdminRoutes.dashboard,
        badges: {
          AdminRoutes.requests: vm.stats?.pendingRequests ?? 0,
          AdminRoutes.supportChats: vm.stats?.supportUnread ?? 0,
        },
        body: AdminGate(
          child: _DashboardBody(),
        ),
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminDashboardViewModel>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminDashboardViewModel>();
    final s = vm.stats;

    return SafeArea(
      child: Column(
        children: [
          AdminPageHeader(
            title: 'Dashboard',
            subtitle: 'Platform overview, quick shortcuts, and recent activity',
            trailing: AdminRefreshButton(
              loading: vm.isLoading,
              onPressed: () => context.read<AdminDashboardViewModel>().load(),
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
                stats: s,
                newUsers: vm.newUsers,
                newItems: vm.newItems,
                newRequests: vm.newRequests,
                newLoans: vm.newLoans,
                newReviews: vm.newReviews,
                newSupportChats: vm.newSupportChats,
              ),
            ),
        ],
      ),
    );
  }
}

enum _ActivitySection { all, operations, community, moderation }

class _DashboardContent extends StatefulWidget {
  final AdminStats? stats;
  final List<AdminUser> newUsers;
  final List<AdminItem> newItems;
  final List<AdminRequest> newRequests;
  final List<AdminLoan> newLoans;
  final List<AdminReview> newReviews;
  final List<AdminSupportChat> newSupportChats;

  const _DashboardContent({
    required this.stats,
    required this.newUsers,
    required this.newItems,
    required this.newRequests,
    required this.newLoans,
    required this.newReviews,
    required this.newSupportChats,
  });

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  _ActivitySection _section = _ActivitySection.all;

  static T? _maybeWatch<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  int _statColumns(double width) {
    if (width < 520) return 1;
    if (width < 820) return 2;
    if (width < 1180) return 3;
    return 6;
  }

  int _shortcutColumns(double width) {
    if (width < 460) return 2;
    if (width < 760) return 4;
    return 8;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accountVm = _maybeWatch<AccountViewModel>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = widget.stats ??
        const AdminStats(
          totalUsers: 0,
          totalAdmins: 0,
          totalItems: 0,
          availableItems: 0,
          totalRequests: 0,
          pendingRequests: 0,
          totalLoans: 0,
          activeLoans: 0,
          returnedLoans: 0,
          totalReviews: 0,
          totalMessages: 0,
          supportChats: 0,
          supportUnread: 0,
        );

    final needsAttention = s.pendingRequests > 0 || s.supportUnread > 0;
    final itemAvailabilityRatio =
        s.totalItems > 0 ? s.availableItems / s.totalItems : 0.0;
    final loanActiveRatio =
        s.totalLoans > 0 ? s.activeLoans / s.totalLoans : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final pad = width < 680 ? 16.0 : 28.0;
        final contentWidth = (width - pad * 2).clamp(240.0, 2400.0);
        final statCols = _statColumns(contentWidth);
        final shortcutCols = _shortcutColumns(contentWidth);
        // QuickDashboardShortcut applies 16px horizontal margin internally.
        final shortcutGridWidth = (contentWidth - 32).clamp(180.0, 2400.0);
        final shortcutTileWidth =
            (shortcutGridWidth - (shortcutCols - 1) * 10) / shortcutCols;
        // Ensure each tile always has ~84px of vertical height so icons + labels
        // never overflow at any viewport width.
        final shortcutAspectRatio = (shortcutTileWidth / 84.0).clamp(0.85, 2.4);
        final twoColTables = width >= 1120;

        final shortcutActions = <QuickShortcutItems>[
          QuickShortcutItems(
            title: 'Users',
            icon: Icons.people_outline_rounded,
            iconColor: scheme.primary,
            alertMessage: s.totalUsers > 0 ? Fmt.count(s.totalUsers) : '',
            alertColor: scheme.primary,
            alertOffset: const Offset(-6, 2),
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.users),
          ),
          QuickShortcutItems(
            title: 'Items',
            icon: Icons.inventory_2_outlined,
            iconColor: scheme.secondary,
            alertMessage: s.availableItems > 0 ? '${s.availableItems} live' : '',
            alertColor: scheme.secondary,
            alertOffset: const Offset(-8, 2),
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.items),
          ),
          QuickShortcutItems(
            title: 'Requests',
            icon: Icons.request_quote_outlined,
            iconColor: s.pendingRequests > 0
                ? scheme.onTertiaryContainer
                : scheme.primary,
            alertMessage:
                s.pendingRequests > 0 ? '${s.pendingRequests} new' : '',
            alertColor: scheme.tertiary,
            alertOffset: const Offset(-8, 2),
            onTap: () => Navigator.of(context)
                .pushReplacementNamed(AdminRoutes.requests),
          ),
          QuickShortcutItems(
            title: 'Loans',
            icon: Icons.library_books_outlined,
            iconColor: scheme.primary,
            alertMessage: s.activeLoans > 0 ? '${s.activeLoans} active' : '',
            alertColor: scheme.primary,
            alertOffset: const Offset(-8, 2),
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.loans),
          ),
          QuickShortcutItems(
            title: 'Reviews',
            icon: Icons.rate_review_outlined,
            iconColor: scheme.primary,
            alertMessage: s.totalReviews > 0 ? Fmt.count(s.totalReviews) : '',
            alertColor: scheme.primary,
            alertOffset: const Offset(-6, 2),
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.reviews),
          ),
          QuickShortcutItems(
            title: 'Support',
            icon: Icons.support_agent_outlined,
            iconColor: s.supportUnread > 0 ? scheme.error : scheme.primary,
            alertMessage: s.supportUnread > 0 ? '${s.supportUnread}!' : '',
            alertColor: scheme.error,
            alertOffset: const Offset(-6, 2),
            onTap: () => Navigator.of(context)
                .pushReplacementNamed(AdminRoutes.supportChats),
          ),
          QuickShortcutItems(
            title: 'Refresh',
            icon: Icons.refresh_rounded,
            iconColor: scheme.onSurfaceVariant,
            onTap: () => context.read<AdminDashboardViewModel>().load(),
          ),
          QuickShortcutItems(
            title: isDark ? 'Light UI' : 'Dark UI',
            icon: isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            iconColor: scheme.onSurfaceVariant,
            onTap: () {
              accountVm?.setThemeMode(isDark ? 'light' : 'dark');
            },
          ),
        ];

        final statCards = [
          AdminStatCard(
            label: 'Users',
            value: Fmt.count(s.totalUsers),
            hint: '${s.totalAdmins} admins',
            icon: Icons.people_outline_rounded,
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.users),
          ),
          AdminStatCard(
            label: 'Items',
            value: Fmt.count(s.totalItems),
            hint: '${s.availableItems} available',
            icon: Icons.inventory_2_outlined,
            accentColor: scheme.secondary,
            accentContainerColor: scheme.secondaryContainer,
            progress: itemAvailabilityRatio,
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.items),
          ),
          AdminStatCard(
            label: 'Active loans',
            value: Fmt.count(s.activeLoans),
            hint: '${s.returnedLoans} returned',
            icon: Icons.library_books_outlined,
            progress: loanActiveRatio,
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.loans),
          ),
          AdminStatCard(
            label: 'Pending requests',
            value: Fmt.count(s.pendingRequests),
            hint: '${s.totalRequests} total',
            icon: Icons.request_quote_outlined,
            accentColor: s.pendingRequests > 0
                ? scheme.onTertiaryContainer
                : scheme.primary,
            accentContainerColor: s.pendingRequests > 0
                ? scheme.tertiaryContainer
                : scheme.primaryContainer,
            highlightHint: s.pendingRequests > 0,
            onTap: () => Navigator.of(context)
                .pushReplacementNamed(AdminRoutes.requests),
          ),
          AdminStatCard(
            label: 'Reviews',
            value: Fmt.count(s.totalReviews),
            hint: '${s.totalMessages} messages sent',
            icon: Icons.rate_review_outlined,
            onTap: () =>
                Navigator.of(context).pushReplacementNamed(AdminRoutes.reviews),
          ),
          AdminStatCard(
            label: 'Support chats',
            value: Fmt.count(s.supportChats),
            hint: s.supportUnread > 0 ? '${s.supportUnread} unread' : 'All read',
            icon: Icons.support_agent_outlined,
            accentColor: s.supportUnread > 0 ? scheme.error : scheme.primary,
            accentContainerColor: s.supportUnread > 0
                ? scheme.errorContainer
                : scheme.primaryContainer,
            highlightHint: s.supportUnread > 0,
            onTap: () => Navigator.of(context)
                .pushReplacementNamed(AdminRoutes.supportChats),
          ),
        ];

        final usersCard = _RecentCard<AdminUser>(
          title: 'Newest users',
          icon: Icons.people_outline_rounded,
          route: AdminRoutes.users,
          rows: widget.newUsers,
          columns: [
            AdminDataColumn<AdminUser>(
              label: 'Account',
              flex: 3,
              render: (u) => AdminCellMain(
                title: u.fullName,
                sub: u.email,
                leading: AdminMiniAvatar(name: u.fullName),
              ),
            ),
            AdminDataColumn<AdminUser>(
              label: 'Role',
              flex: 2,
              render: (u) => AdminBadge(status: u.role),
            ),
            AdminDataColumn<AdminUser>(
              label: 'Joined',
              flex: 2,
              render: (u) => Text(
                Fmt.day(u.createdAt?.toIso8601String() ?? ''),
                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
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
          ],
          onRowTap: (u) => Navigator.of(context).pushNamed(
            AdminRoutes.userDetail,
            arguments: u.id,
          ),
        );

        final itemsCard = _RecentCard<AdminItem>(
          title: 'Newest items',
          icon: Icons.inventory_2_outlined,
          route: AdminRoutes.items,
          rows: widget.newItems,
          columns: [
            AdminDataColumn<AdminItem>(
              label: 'Listing',
              flex: 3,
              render: (i) => AdminCellMain(
                title: i.title,
                sub: i.category ?? 'Uncategorized',
              ),
            ),
            AdminDataColumn<AdminItem>(
              label: 'Owner',
              flex: 2,
              render: (i) => Text(
                i.ownerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            AdminDataColumn<AdminItem>(
              label: 'Status',
              flex: 2,
              render: (i) => AdminBadge(
                status: i.isAvailable ? 'available' : 'unavailable',
                showDot: true,
              ),
            ),
          ],
          onRowTap: (i) => Navigator.of(context).pushNamed(
            AdminRoutes.itemDetail,
            arguments: i.id,
          ),
        );

        final requestsCard = _RecentCard<AdminRequest>(
          title: 'Newest requests',
          icon: Icons.request_quote_outlined,
          route: AdminRoutes.requests,
          rows: widget.newRequests,
          columns: [
            AdminDataColumn<AdminRequest>(
              label: 'Item & requester',
              flex: 3,
              render: (r) => AdminCellMain(
                title: r.itemTitle,
                sub: r.requesterName,
              ),
            ),
            AdminDataColumn<AdminRequest>(
              label: 'Status',
              flex: 2,
              render: (r) => AdminBadge(status: r.status, showDot: true),
            ),
            AdminDataColumn<AdminRequest>(
              label: 'Period',
              flex: 2,
              render: (r) => Text(
                Fmt.range(r.startDate, r.endDate),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
          onRowTap: (r) => Navigator.of(context).pushNamed(
            AdminRoutes.requestDetail,
            arguments: r.id,
          ),
        );

        final loansCard = _RecentCard<AdminLoan>(
          title: 'Newest loans',
          icon: Icons.library_books_outlined,
          route: AdminRoutes.loans,
          rows: widget.newLoans,
          columns: [
            AdminDataColumn<AdminLoan>(
              label: 'Item & borrower',
              flex: 3,
              render: (l) => AdminCellMain(
                title: l.itemTitle,
                sub: l.borrowerName,
              ),
            ),
            AdminDataColumn<AdminLoan>(
              label: 'Owner',
              flex: 2,
              render: (l) => Text(
                l.ownerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            AdminDataColumn<AdminLoan>(
              label: 'Stage',
              flex: 2,
              render: (l) => AdminBadge(status: l.stage, showDot: true),
            ),
          ],
          onRowTap: (l) => Navigator.of(context).pushNamed(
            AdminRoutes.loanDetail,
            arguments: l.id,
          ),
        );

        final reviewsCard = _RecentCard<AdminReview>(
          title: 'Newest reviews',
          icon: Icons.rate_review_outlined,
          route: AdminRoutes.reviews,
          rows: widget.newReviews,
          columns: [
            AdminDataColumn<AdminReview>(
              label: 'Item & reviewer',
              flex: 3,
              render: (r) => AdminCellMain(
                title: r.itemTitle,
                sub: r.reviewerName ?? 'User #${r.reviewerId}',
              ),
            ),
            AdminDataColumn<AdminReview>(
              label: 'Rating',
              flex: 2,
              render: (r) => AdminBadge(
                status: r.rating <= 2 ? 'poor' : 'fair',
                icon: Icons.star_rounded,
                textOverride: '${r.rating}.0',
                bgOverride: scheme.tertiaryContainer,
                fgOverride: scheme.onTertiaryContainer,
              ),
            ),
            AdminDataColumn<AdminReview>(
              label: 'Comment',
              flex: 3,
              render: (r) => Text(
                (r.comment == null || r.comment!.trim().isEmpty)
                    ? '—'
                    : r.comment!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
          onRowTap: (r) => Navigator.of(context).pushNamed(
            AdminRoutes.reviewDetail,
            arguments: r.id,
          ),
        );

        final chatsCard = _RecentCard<AdminSupportChat>(
          title: 'Newest support chats',
          icon: Icons.support_agent_outlined,
          route: AdminRoutes.supportChats,
          rows: widget.newSupportChats,
          columns: [
            AdminDataColumn<AdminSupportChat>(
              label: 'User',
              flex: 3,
              render: (c) => AdminCellMain(
                title: c.participantName,
                sub: c.lastMessage ?? 'No messages yet',
                leading: AdminMiniAvatar(name: c.participantName),
              ),
            ),
            AdminDataColumn<AdminSupportChat>(
              label: 'Status',
              flex: 2,
              render: (c) => AdminBadge(
                status: c.unreadCount > 0 ? 'unread' : 'read',
                textOverride:
                    c.unreadCount > 0 ? '${c.unreadCount} unread' : 'Read',
                showDot: c.unreadCount > 0,
              ),
            ),
            AdminDataColumn<AdminSupportChat>(
              label: 'Activity',
              flex: 2,
              render: (c) => Text(
                c.lastMessageAt != null ? Fmt.ago(c.lastMessageAt) : '—',
                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
          onRowTap: (c) => Navigator.of(context).pushNamed(
            AdminRoutes.supportChatDetail,
            arguments: c.id,
          ),
        );

        final visibleCards = switch (_section) {
          _ActivitySection.all => [
            usersCard,
            itemsCard,
            requestsCard,
            loansCard,
            reviewsCard,
            chatsCard,
          ],
          _ActivitySection.operations => [requestsCard, loansCard],
          _ActivitySection.community => [usersCard, itemsCard],
          _ActivitySection.moderation => [reviewsCard, chatsCard],
        };

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 20, pad, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (needsAttention) ...[
                _AttentionBar(
                  pendingRequests: s.pendingRequests,
                  supportUnread: s.supportUnread,
                ),
                const SizedBox(height: 18),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: QuickDashboardShortcut(
                  title: 'Quick workspace shortcuts',
                  crossAxisCount: shortcutCols,
                  spacing: 10,
                  iconSize: 26,
                  textSize: 12.5,
                  childAspectRatio: shortcutAspectRatio,
                  actions: shortcutActions,
                ),
              ),
              const SizedBox(height: 18),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: statCards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: statCols,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  mainAxisExtent: 142,
                ),
                itemBuilder: (_, i) => statCards[i],
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Recent activity',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SectionChip(
                    label: 'All',
                    selected: _section == _ActivitySection.all,
                    onTap: () => setState(() => _section = _ActivitySection.all),
                  ),
                  _SectionChip(
                    label: 'Operations',
                    selected: _section == _ActivitySection.operations,
                    onTap: () =>
                        setState(() => _section = _ActivitySection.operations),
                  ),
                  _SectionChip(
                    label: 'Community',
                    selected: _section == _ActivitySection.community,
                    onTap: () =>
                        setState(() => _section = _ActivitySection.community),
                  ),
                  _SectionChip(
                    label: 'Support & Reviews',
                    selected: _section == _ActivitySection.moderation,
                    onTap: () =>
                        setState(() => _section = _ActivitySection.moderation),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (twoColTables)
                Column(
                  children: [
                    for (var i = 0; i < visibleCards.length; i += 2) ...[
                      if (i > 0) const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: visibleCards[i]),
                          const SizedBox(width: 16),
                          Expanded(
                            child: i + 1 < visibleCards.length
                                ? visibleCards[i + 1]
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ],
                  ],
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < visibleCards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      visibleCards[i],
                    ],
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SectionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected ? scheme.primary.withValues(alpha: 0.4) : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _AttentionBar extends StatelessWidget {
  final int pendingRequests;
  final int supportUnread;

  const _AttentionBar({
    required this.pendingRequests,
    required this.supportUnread,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.tertiary.withValues(alpha: 0.35),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 18,
                color: scheme.onTertiaryContainer,
              ),
              const SizedBox(width: 8),
              Text(
                'Needs attention:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onTertiaryContainer,
                ),
              ),
            ],
          ),
          if (pendingRequests > 0)
            _AttentionChip(
              label:
                  '$pendingRequests pending ${pendingRequests == 1 ? 'request' : 'requests'}',
              onTap: () => Navigator.of(context)
                  .pushReplacementNamed(AdminRoutes.requests),
            ),
          if (supportUnread > 0)
            _AttentionChip(
              label:
                  '$supportUnread unread support ${supportUnread == 1 ? 'message' : 'messages'}',
              onTap: () => Navigator.of(context)
                  .pushReplacementNamed(AdminRoutes.supportChats),
            ),
        ],
      ),
    );
  }
}

class _AttentionChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AttentionChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: scheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Label + View all" panel wrapping a compact, non-scrolling [AdminDataTable].
class _RecentCard<T> extends StatelessWidget {
  final String title;
  final IconData icon;
  final String route;
  final List<T> rows;
  final List<AdminDataColumn<T>> columns;
  final void Function(T row) onRowTap;

  const _RecentCard({
    required this.title,
    required this.icon,
    required this.route,
    required this.rows,
    required this.columns,
    required this.onRowTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushReplacementNamed(route),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                label: const Text('View all'),
              ),
            ],
          ),
        ),
        AdminDataTable<T>(
          rows: rows,
          columns: columns,
          shrinkWrap: true,
          minWidth: 420,
          emptyMessage: 'No records yet.',
          onRowTap: onRowTap,
        ),
      ],
    );
  }
}
