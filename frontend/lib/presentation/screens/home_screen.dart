import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../widgets/app_widgets.dart';
import '../viewmodels/account_viewmodel.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/community_viewmodel.dart';
import '../viewmodels/favorites_viewmodel.dart';
import '../viewmodels/fingerprint_viewmodel.dart';
import '../viewmodels/item_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/notification_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import '../viewmodels/review_viewmodel.dart';
import '../viewmodels/group_viewmodel.dart';
import '../utils/notification_generator.dart';
import './add_item_screen.dart';
import './all_items_screen.dart';
import './item_details_screen.dart';
import './loans_screen.dart';
import './requests_screen.dart';
import './profile_screen.dart';
import './notifications_screen.dart';
import './wanted_board_screen.dart';

/// Main screen with bottom navigation bar (Home / Requests / Loans / Profile).
///
/// Coordinates data loading across all tabs and hosts the tab views in an
/// [IndexedStack] driven by [AppNav.tabIndex]. A floating [Add Item] button
/// sits in the reserved center gap between Requests and Loans.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    AppNav.tabIndex.value = 0;
    AppNav.tabIndex.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final account = context.read<AccountViewModel>();
      final notifications = context.read<NotificationViewModel>();
      final favorites = context.read<FavoritesViewModel>();
      final groups = context.read<GroupViewModel>();
      final fingerprint = context.read<FingerprintViewModel>();
      CommunityViewModel? community;
      try {
        community = context.read<CommunityViewModel>();
      } catch (_) {}
      final userId = context.read<AuthViewModel>().user?.id;
      await _loadEverything();
      if (!mounted) return;
      await account.loadPreferences();
      await community?.loadBlocked();
      // Only the signed-in user's own inbox is loaded, so notifications never
      // cross over between accounts on the same device.
      if (userId != null) {
        await notifications.load(userId);
        await favorites.load(userId);
        await groups.loadJoined(userId);
      }
      await fingerprint.load();
      if (!mounted) return;
      _syncNotifications();
    });
  }

  @override
  void dispose() {
    AppNav.tabIndex.removeListener(_onTabChanged);
    super.dispose();
  }

  // Loads the data of all tabs once.
  Future<void> _loadEverything() async {
    final items = context.read<ItemViewModel>();
    final requests = context.read<RequestViewModel>();
    final loans = context.read<LoanViewModel>();
    final reviews = context.read<ReviewViewModel>();
    final groups = context.read<GroupViewModel>();
    await Future.wait([
      items.load(),
      items.loadMine(),
      requests.load(),
      loans.load(),
      reviews.loadReceived(),
      reviews.loadGiven(),
      groups.load(),
    ]);
  }

  // When the user opens a tab, refresh its data.
  void _onTabChanged() {
    if (!mounted) return;
    setState(() {});
    switch (AppNav.tabIndex.value) {
      case 0:
        context.read<ItemViewModel>().load();
        break;
      case 1:
        context.read<RequestViewModel>().load();
        break;
      case 2:
        context.read<LoanViewModel>().load();
        context.read<ReviewViewModel>().loadGiven();
        break;
      case 3:
        context.read<LoanViewModel>().load();
        context.read<ItemViewModel>().loadMine();
        context.read<ReviewViewModel>().loadReceived();
        context.read<GroupViewModel>().load();
        break;
    }
  }

  // Generates notifications from the current requests/loans and merges them.
  Future<void> _syncNotifications() async {
    final requests = context.read<RequestViewModel>();
    final loans = context.read<LoanViewModel>();
    final notifications = context.read<NotificationViewModel>();
    final generated = NotificationGenerator.generate(
      sent: requests.sent,
      received: requests.received,
      activeBorrowing: loans.activeBorrowing,
      activeLending: loans.activeLending,
    );
    await notifications.mergeGenerated(generated);
  }

  Widget _navigationItem({
    required int index,
    required IconData icon,
    IconData? selectedIcon,
    required String label,
    int badgeCount = 0,
  }) {
    final selected = AppNav.tabIndex.value == index;
    final iconWidget = Icon(
      selected ? (selectedIcon ?? icon) : icon,
      color: selected
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => AppNav.tabIndex.value = index,
          child: SizedBox(
            height: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                badgeCount > 0
                    ? Badge.count(count: badgeCount, child: iconWidget)
                    : iconWidget,
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final index = AppNav.tabIndex.value;
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [
          HomeTab(),
          RequestsScreen(),
          LoansScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outline)),
        ),
        child: BottomAppBar(
          height: 72,
          padding: EdgeInsets.zero,
          shape: const CircularNotchedRectangle(),
          notchMargin: 8,
          child: Row(
            children: [
              _navigationItem(
                index: 0,
                icon: Icons.home_outlined,
                selectedIcon: Icons.home,
                label: 'Home',
              ),
              _navigationItem(
                index: 1,
                icon: Icons.inbox_outlined,
                selectedIcon: Icons.inbox,
                label: 'Requests',
                badgeCount: context.watch<RequestViewModel>().pendingReceived,
              ),
              const SizedBox(width: 72),
              _navigationItem(index: 2, icon: Icons.repeat, label: 'Loans'),
              _navigationItem(
                index: 3,
                icon: Icons.person_outline,
                selectedIcon: Icons.person,
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        shape: const CircleBorder(),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddItemScreen()),
        ),
        child: Icon(Icons.add, color: scheme.primary),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}

/// Home tab (the item feed).
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  // Wait until the user stops typing, then search.
  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) context.read<ItemViewModel>().setSearch(text);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final itemViewModel = context.watch<ItemViewModel>();
    final authViewModel = context.watch<AuthViewModel>();
    final notifications = context.watch<NotificationViewModel>();
    final firstName = (authViewModel.user?.fullName ?? '')
        .trim()
        .split(' ')
        .first;
    final items = itemViewModel.visibleItems;
    final unreadCount = notifications.unreadCount;
    const tabs = ['all', 'peer', 'group'];

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: itemViewModel.load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hello + bell
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Hello, $firstName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        Stack(
                          children: [
                            IconButton(
                              color: scheme.primary,
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsScreen(),
                                ),
                              ),
                              icon: const Icon(Icons.notifications_none),
                            ),
                            if (unreadCount > 0)
                              Positioned(
                                right: 6,
                                top: 6,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.error,
                                    shape: BoxShape.circle,
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                    minHeight: 16,
                                  ),
                                  child: Text(
                                    unreadCount.toString(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onError,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // University
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: scheme.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppStatic.universityOf(
                              authViewModel.user?.email ?? '',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Search bar
                    TextField(
                      controller: _search,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'What do you need for campus?',
                        prefixIcon: Icon(
                          Icons.search,
                          color: scheme.onSurfaceVariant,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            Icons.tune,
                            color: itemViewModel.hasActiveFilters
                                ? scheme.tertiary
                                : scheme.primary,
                          ),
                          onPressed: () => showItemFilterSheet(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SegmentedTabs(
                      labels: const ['All items', 'Peer items', 'Group items'],
                      selected: tabs.indexOf(itemViewModel.typeFilter),
                      onChanged: (i) => itemViewModel.setType(tabs[i]),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ActionChip(
                            avatar: Icon(Icons.campaign_outlined, size: 17, color: scheme.primary),
                            label: const Text('Wanted board'),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const WantedBoardScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            label: const Text('Most borrowed'),
                            selected: itemViewModel.sortBy == 'most_borrowed',
                            onSelected: (v) => itemViewModel.setSort(
                              v ? 'most_borrowed' : 'newest',
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            label: const Text('Exam essentials'),
                            selected: itemViewModel.onlyExamEssential,
                            onSelected: (v) =>
                                itemViewModel.setExamEssential(v),
                          ),
                          const SizedBox(width: 8),
                          ActionChip(
                            avatar: Icon(Icons.storefront_outlined, size: 17, color: scheme.primary),
                            label: const Text('Campus partners'),
                            onPressed: () => _showPartnersDialog(context),
                          ),
                        ],
                      ),
                    ),
                    if (itemViewModel.isOffline) ...[
                      const SizedBox(height: 12),
                      InfoBanner(
                        icon: Icons.cloud_off_outlined,
                        text:
                            'Offline mode · showing cached listings. Pull down to refresh.',
                        bg: scheme.tertiaryContainer,
                        fg: scheme.onTertiaryContainer,
                      ),
                    ],
                    const SizedBox(height: 18),
                    SectionHeader(
                      title: 'Ready to borrow',
                      actionText: 'See all',
                      onAction: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AllItemsScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),

            // The grid (or loading / error / empty)
            if (itemViewModel.isLoading && itemViewModel.items.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (itemViewModel.error != null && itemViewModel.items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorState(
                  message: itemViewModel.error!,
                  onRetry: itemViewModel.load,
                ),
              )
            else if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Nothing here yet',
                  message: 'Be the first to list an item for your campus.',
                  action: SizedBox(
                    width: 180,
                    child: ElevatedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AddItemScreen(),
                        ),
                      ),
                      child: const Text('List an item'),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 278,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => ItemCard(
                      item: items[i],
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ItemDetailsScreen(item: items[i]),
                        ),
                      ),
                    ),
                    childCount: items.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showPartnersDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Campus Partners & Clubs'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '• Patan Print & Thesis Center — 15% off project binding for BorrowCircle members.\n'
              '• Campus Electronics Repair Lab — free diagnostics for verified club items.\n'
              '• IoT & Robotics Club Inventories — borrow kits via Group items.',
              style: TextStyle(height: 1.45),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
