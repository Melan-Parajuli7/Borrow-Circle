import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/viewmodels/auth_viewmodel.dart';

/// Shell shared by every guarded admin screen.
///
/// Mirrors the old `AdminLayout`: a narrow rail with the dashboard sections
/// on the left and the page body on the right. Tapping a rail item replaces
/// the current route, so the admin section stays a flat set of pages — like
/// the React app's `AdminLayout` + `ProtectedRoute`.
class AdminLayout extends StatelessWidget {
  /// The page body.
  final Widget body;

  /// The route currently displayed, used to highlight the rail item.
  final String currentRoute;

  const AdminLayout({
    super.key,
    required this.body,
    required this.currentRoute,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Row(
        children: [
          // ---------- rail ----------
          Container(
            width: 220,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              border: Border(
                right: BorderSide(color: scheme.outlineVariant, width: 1),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Image.asset(
                        'assets/icons/borrowcircle_icon.jpeg',
                        width: 32,
                        height: 32,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.swap_horiz_rounded,
                          color: scheme.primary,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'BorrowCircle',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ..._railItems.map(
                  (item) => AdminRailItem(
                    icon: item.icon,
                    label: item.label,
                    selected: currentRoute == item.route,
                    onTap: () {
                      Navigator.of(context)
                          .pushReplacementNamed(item.route);
                    },
                  ),
                ),
                const Spacer(),
                AdminRailItem(
                  icon: Icons.logout,
                  label: 'Logout',
                  selected: false,
                  onTap: () async {
                    await context.read<AuthViewModel>().logout();
                    if (!context.mounted) return;
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      AdminRoutes.login,
                      (route) => false,
                    );
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
          VerticalDivider(
            color: scheme.outlineVariant,
            width: 1,
          ),
          // ---------- body ----------
          Expanded(
            child: body,
          ),
        ],
      ),
    );
  }

  static final List<_RailItem> _railItems = [
    _RailItem(
      route: AdminRoutes.dashboard,
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
    ),
    _RailItem(
      route: AdminRoutes.users,
      label: 'Users',
      icon: Icons.people_outline,
    ),
    _RailItem(
      route: AdminRoutes.items,
      label: 'Items',
      icon: Icons.inventory_2_outlined,
    ),
    _RailItem(
      route: AdminRoutes.requests,
      label: 'Requests',
      icon: Icons.request_quote_outlined,
    ),
    _RailItem(
      route: AdminRoutes.loans,
      label: 'Loans',
      icon: Icons.library_books_outlined,
    ),
    _RailItem(
      route: AdminRoutes.reviews,
      label: 'Reviews',
      icon: Icons.rate_review_outlined,
    ),
    _RailItem(
      route: AdminRoutes.supportChats,
      label: 'Support chats',
      icon: Icons.support_agent_outlined,
    ),
  ];
}

class _RailItem {
  final String route;
  final String label;
  final IconData icon;
  _RailItem({required this.route, required this.label, required this.icon});
}

/// One rail item: icon + label, highlighted when selected.
class AdminRailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const AdminRailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 52,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppColors.primary
                        : scheme.onSurfaceVariant,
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
