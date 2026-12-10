import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../utils/format.dart';
import '../widgets/app_widgets.dart';
import '../viewmodels/item_viewmodel.dart';
import './item_details_screen.dart';
import './notifications_screen.dart';

/// Screen showing all items with search and filters.
class AllItemsScreen extends StatefulWidget {
  const AllItemsScreen({super.key});

  @override
  State<AllItemsScreen> createState() => _AllItemsScreenState();
}

class _AllItemsScreenState extends State<AllItemsScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 220) {
      context.read<ItemViewModel>().loadMore();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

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
    final items = itemViewModel.visibleItems;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: itemViewModel.load,
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'All Items',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          SquareIconButton(
                            icon: Icons.notifications_none,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const NotificationsScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _search,
                        onChanged: _onSearchChanged,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search items...',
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
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final entry in const [
                              ('newest', 'Newest'),
                              ('most_borrowed', 'Most borrowed'),
                              ('price_asc', 'Lowest rent'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(entry.$2),
                                  selected: itemViewModel.sortBy == entry.$1,
                                  onSelected: (_) =>
                                      itemViewModel.setSort(entry.$1),
                                ),
                              ),
                            FilterChip(
                              label: const Text('Exam picks'),
                              selected: itemViewModel.onlyExamEssential,
                              onSelected: (v) =>
                                  itemViewModel.setExamEssential(v),
                            ),
                          ],
                        ),
                      ),
                      if (itemViewModel.isOffline) ...[
                        const SizedBox(height: 10),
                        InfoBanner(
                          icon: Icons.cloud_off_outlined,
                          text:
                              'Offline mode · showing cached items. Pull down to retry.',
                          bg: scheme.tertiaryContainer,
                          fg: scheme.onTertiaryContainer,
                        ),
                      ],
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              if (itemViewModel.isLoading && items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (itemViewModel.error != null && items.isEmpty)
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
                    title: 'No items found',
                    message: 'Try adjusting your search or filters.',
                    action: SizedBox(
                      width: 180,
                      child: OutlinedButton(
                        onPressed: itemViewModel.load,
                        child: const Text('Clear filters'),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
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
              if (itemViewModel.isSaving && itemViewModel.hasMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for filtering the item feed by category, condition, price,
/// pickup zone, availability dates, exam essentials, and availability.
Future<void> showItemFilterSheet(BuildContext context) async {
  final itemViewModel = context.read<ItemViewModel>();
  final scheme = Theme.of(context).colorScheme;
  String? category = itemViewModel.category;
  String? condition = itemViewModel.condition;
  bool onlyAvailable = itemViewModel.onlyAvailable;
  bool onlyExam = itemViewModel.onlyExamEssential;
  String? pickupZone = itemViewModel.pickupZone;
  final maxPriceCtrl = TextEditingController(
    text: itemViewModel.maxPrice != null
        ? itemViewModel.maxPrice!.toStringAsFixed(0)
        : '',
  );
  final fromCtrl = TextEditingController(
    text: itemViewModel.availableFrom ?? '',
  );
  final toCtrl = TextEditingController(text: itemViewModel.availableTo ?? '');

  Future<void> pickDate(
    BuildContext sheetCtx,
    TextEditingController ctrl,
    VoidCallback refresh,
  ) async {
    final d = await showDatePicker(
      context: sheetCtx,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (d != null) {
      ctrl.text = Fmt.toApi(d);
      refresh();
    }
  }

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Filters',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Category',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in AppStatic.categories)
                      ChoiceChip(
                        label: Text(c),
                        selected: category == c,
                        onSelected: (v) =>
                            setSheet(() => category = v ? c : null),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Condition',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in AppStatic.conditions)
                      ChoiceChip(
                        label: Text(AppStatic.pretty(c)),
                        selected: condition == c,
                        onSelected: (v) =>
                            setSheet(() => condition = v ? c : null),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pickup location',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final z in AppStatic.pickupZones)
                      ChoiceChip(
                        label: Text(z),
                        selected: pickupZone == z,
                        onSelected: (v) =>
                            setSheet(() => pickupZone = v ? z : null),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: maxPriceCtrl,
                  label: 'Max daily rent (Rs.)',
                  hint: 'e.g., 100',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: fromCtrl,
                        label: 'Available from',
                        hint: 'Optional',
                        readOnly: true,
                        suffixIcon: Icons.calendar_today,
                        onTap: () =>
                            pickDate(sheetContext, fromCtrl, () => setSheet(() {})),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppTextField(
                        controller: toCtrl,
                        label: 'Available to',
                        hint: 'Optional',
                        readOnly: true,
                        suffixIcon: Icons.calendar_today,
                        onTap: () =>
                            pickDate(sheetContext, toCtrl, () => setSheet(() {})),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Only available items',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  value: onlyAvailable,
                  activeColor: scheme.primary,
                  onChanged: (v) => setSheet(() => onlyAvailable = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Exam-week essentials only',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  value: onlyExam,
                  activeColor: scheme.primary,
                  onChanged: (v) => setSheet(() => onlyExam = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          itemViewModel.applyFilters(
                            category: null,
                            condition: null,
                            onlyAvailable: false,
                            minPrice: null,
                            maxPrice: null,
                            pickupZone: null,
                            onlyExamEssential: false,
                            availableFrom: null,
                            availableTo: null,
                          );
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Clear'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          final maxP = double.tryParse(
                            maxPriceCtrl.text.trim(),
                          );
                          itemViewModel.applyFilters(
                            category: category,
                            condition: condition,
                            onlyAvailable: onlyAvailable,
                            maxPrice: maxP,
                            pickupZone: pickupZone,
                            onlyExamEssential: onlyExam,
                            availableFrom: fromCtrl.text.trim().isEmpty
                                ? null
                                : fromCtrl.text.trim(),
                            availableTo: toCtrl.text.trim().isEmpty
                                ? null
                                : toCtrl.text.trim(),
                          );
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Apply'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
