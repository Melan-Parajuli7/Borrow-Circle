import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/viewmodels/account_viewmodel.dart';
import '../../../presentation/viewmodels/admin_dashboard_viewmodel.dart';
import '../../../presentation/viewmodels/auth_viewmodel.dart';

/// Shell shared by every guarded admin screen.
///
/// Responsive three-mode navigation:
/// - Wide (`>= 1024px`): 256px sidebar with grouped sections, live badges,
///   theme switcher, admin profile card, and logout.
/// - Medium (`640..1023px`): compact 76px icon rail with tooltips & dot badges.
/// - Narrow (`< 640px`): top mobile bar with drawer toggle so main content gets
///   full horizontal width.
class AdminLayout extends StatelessWidget {
  /// The page body.
  final Widget body;

  /// The route currently displayed, used to highlight the rail item.
  final String currentRoute;

  /// Optional count badges keyed by route (e.g. pending requests, unread chats).
  final Map<String, int> badges;

  const AdminLayout({
    super.key,
    required this.body,
    required this.currentRoute,
    this.badges = const {},
  });

  static T? _maybeWatch<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Map<String, int> _resolvedBadges(BuildContext context) {
    final dash = _maybeWatch<AdminDashboardViewModel>(context);
    final stats = dash?.stats;
    if (stats == null) return badges;
    return {
      AdminRoutes.requests: badges[AdminRoutes.requests] ?? stats.pendingRequests,
      AdminRoutes.supportChats:
          badges[AdminRoutes.supportChats] ?? stats.supportUnread,
      ...badges,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final useDrawer = width < 640;
    final compact = !useDrawer && width < 1024;
    final resolvedBadges = _resolvedBadges(context);

    if (useDrawer) {
      return Scaffold(
        backgroundColor: scheme.surfaceContainerLowest,
        drawer: Drawer(
          width: 268,
          backgroundColor: scheme.surface,
          child: _SidebarContent(
            currentRoute: currentRoute,
            badges: resolvedBadges,
            compact: false,
            inDrawer: true,
          ),
        ),
        body: Column(
          children: [
            _MobileAdminTopBar(scheme: scheme),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: compact ? 76 : 256,
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(
                right: BorderSide(color: scheme.outlineVariant, width: 1),
              ),
            ),
            child: _SidebarContent(
              currentRoute: currentRoute,
              badges: resolvedBadges,
              compact: compact,
              inDrawer: false,
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _MobileAdminTopBar extends StatelessWidget {
  const _MobileAdminTopBar({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Builder(
            builder: (ctx) => IconButton(
              icon: Icon(Icons.menu_rounded, color: scheme.onSurface),
              tooltip: 'Open navigation',
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
          const SizedBox(width: 8),
          _BrandMark(scheme: scheme, size: 30),
          const SizedBox(width: 10),
          Text(
            'BorrowCircle Admin',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarContent extends StatelessWidget {
  const _SidebarContent({
    required this.currentRoute,
    required this.badges,
    required this.compact,
    required this.inDrawer,
  });

  final String currentRoute;
  final Map<String, int> badges;
  final bool compact;
  final bool inDrawer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final auth = context.watch<AuthViewModel>();
    final user = auth.user;
    final accountVm = AdminLayout._maybeWatch<AccountViewModel>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    void navigateTo(String route) {
      if (inDrawer) Navigator.of(context).pop();
      if (currentRoute == route) return;
      Navigator.of(context).pushReplacementNamed(route);
    }

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 20,
              20,
              compact ? 8 : 20,
              18,
            ),
            child: compact
                ? Center(child: _BrandMark(scheme: scheme))
                : Row(
                    children: [
                      _BrandMark(scheme: scheme),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BorrowCircle',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: -0.2,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'ADMIN PORTAL',
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final group in _navGroups) ...[
                    if (!compact)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                        child: Text(
                          group.heading,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 4),
                    for (final item in group.items)
                      AdminRailItem(
                        icon: currentRoute == item.route
                            ? item.activeIcon
                            : item.icon,
                        label: item.label,
                        compact: compact,
                        selected: currentRoute == item.route,
                        badge: badges[item.route] ?? 0,
                        onTap: () => navigateTo(item.route),
                      ),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
            ),
          ),
          Divider(color: scheme.outlineVariant, height: 1),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 14,
              12,
              compact ? 8 : 14,
              14,
            ),
            child: Column(
              children: [
                if (!compact && user != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: scheme.primaryContainer,
                          child: Text(
                            _initials(user.fullName),
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Administrator',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (accountVm != null)
                          Tooltip(
                            message: isDark
                                ? 'Switch to light mode'
                                : 'Switch to dark mode',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => accountVm.setThemeMode(
                                isDark ? 'light' : 'dark',
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  isDark
                                      ? Icons.light_mode_outlined
                                      : Icons.dark_mode_outlined,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (compact && accountVm != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: AdminRailItem(
                      icon: isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      label: isDark ? 'Light mode' : 'Dark mode',
                      compact: true,
                      selected: false,
                      onTap: () =>
                          accountVm.setThemeMode(isDark ? 'light' : 'dark'),
                    ),
                  ),
                AdminRailItem(
                  icon: Icons.logout_rounded,
                  label: 'Sign out',
                  compact: compact,
                  selected: false,
                  isDestructive: true,
                  onTap: () async {
                    await context.read<AuthViewModel>().logout();
                    if (!context.mounted) return;
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      AdminRoutes.login,
                      (route) => false,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return 'A';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  static final List<_NavGroup> _navGroups = [
    _NavGroup(
      heading: 'OVERVIEW',
      items: [
        _RailItem(
          route: AdminRoutes.dashboard,
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
        ),
      ],
    ),
    _NavGroup(
      heading: 'PLATFORM',
      items: [
        _RailItem(
          route: AdminRoutes.users,
          label: 'Users',
          icon: Icons.people_outline,
          activeIcon: Icons.people_rounded,
        ),
        _RailItem(
          route: AdminRoutes.items,
          label: 'Items',
          icon: Icons.inventory_2_outlined,
          activeIcon: Icons.inventory_2_rounded,
        ),
        _RailItem(
          route: AdminRoutes.requests,
          label: 'Requests',
          icon: Icons.request_quote_outlined,
          activeIcon: Icons.request_quote_rounded,
        ),
        _RailItem(
          route: AdminRoutes.loans,
          label: 'Loans',
          icon: Icons.library_books_outlined,
          activeIcon: Icons.library_books_rounded,
        ),
      ],
    ),
    _NavGroup(
      heading: 'MODERATION & SUPPORT',
      items: [
        _RailItem(
          route: AdminRoutes.reviews,
          label: 'Reviews',
          icon: Icons.rate_review_outlined,
          activeIcon: Icons.rate_review_rounded,
        ),
        _RailItem(
          route: AdminRoutes.supportChats,
          label: 'Support chats',
          icon: Icons.support_agent_outlined,
          activeIcon: Icons.support_agent_rounded,
        ),
      ],
    ),
  ];
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.scheme, this.size = 40});

  final ColorScheme scheme;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.12),
    decoration: BoxDecoration(
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.2),
      child: Image.asset(
        'assets/icons/borrowcircle_icon.jpeg',
        errorBuilder: (_, _, _) =>
            Icon(Icons.swap_horiz_rounded, color: scheme.primary, size: size * 0.55),
      ),
    ),
  );
}

class _NavGroup {
  final String heading;
  final List<_RailItem> items;
  _NavGroup({required this.heading, required this.items});
}

class _RailItem {
  final String route;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  _RailItem({
    required this.route,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// One rail item: icon + label, highlighted when selected.
class AdminRailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final int badge;
  final bool isDestructive;
  final VoidCallback onTap;

  const AdminRailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    this.compact = false,
    this.badge = 0,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fgColor = isDestructive
        ? scheme.error
        : selected
            ? scheme.primary
            : scheme.onSurfaceVariant;

    return Tooltip(
      message: compact ? label : '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          hoverColor: isDestructive
              ? scheme.error.withValues(alpha: 0.08)
              : scheme.primary.withValues(alpha: 0.06),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 44,
            margin: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12),
              child: Row(
                mainAxisAlignment: compact
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  if (!compact && selected) ...[
                    Container(
                      width: 3,
                      height: 18,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                  Icon(icon, size: 20, color: fgColor),
                  if (!compact) ...[
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? scheme.primary : fgColor,
                        ),
                      ),
                    ),
                    if (badge > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? scheme.primary : scheme.tertiary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: TextStyle(
                            color: selected ? scheme.onPrimary : scheme.onTertiary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ] else if (badge > 0)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(left: 2),
                      decoration: BoxDecoration(
                        color: scheme.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
