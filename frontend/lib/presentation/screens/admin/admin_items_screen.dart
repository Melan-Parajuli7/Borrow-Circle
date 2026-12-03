import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_static.dart';
import '../../../data/models/admin_item.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_items_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Admin items screen: every listing with search and filters.
class AdminItemsScreen extends StatefulWidget {
  const AdminItemsScreen({super.key});

  @override
  State<AdminItemsScreen> createState() => _AdminItemsScreenState();
}

class _AdminItemsScreenState extends State<AdminItemsScreen> {
  final _search = TextEditingController();
  String? _category;
  String? _condition;
  String? _availability;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminItemsViewModel>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final vm = context.read<AdminItemsViewModel>();
    await vm.setSearch(_search.text);
    if (!mounted) return;
    await vm.applyFilters(
      category: _category,
      condition: _condition,
      available: _availability == null
          ? null
          : _availability == 'available',
    );
  }

  Future<void> _clear() async {
    setState(() {
      _search.clear();
      _category = null;
      _condition = null;
      _availability = null;
    });
    await context.read<AdminItemsViewModel>().clearFilters();
  }

  void _openDetail(AdminItem item) {
    Navigator.of(context).pushNamed(AdminRoutes.itemDetail, arguments: item.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminItemsViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return AdminLayout(
      currentRoute: AdminRoutes.items,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: 'Items',
                subtitle: 'Browse and moderate community item listings',
                badge: vm.total > 0
                    ? AdminBadge(
                        status: 'user',
                        textOverride: '${Fmt.count(vm.total)} listings',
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
                        searchLabel: 'Search listings…',
                        search: _search.text,
                        onSearchChanged: (_) {},
                        filterLabel: 'Category',
                        filterValue: _category,
                        filterItems: AppStatic.categories
                            .map((c) => AdminFilterOption(value: c, label: c))
                            .toList(),
                        onFilterChanged: (v) {
                          setState(() => _category = v);
                          _apply();
                        },
                        filterLabel2: 'Condition',
                        filterValue2: _condition,
                        filterItems2: AppStatic.conditions
                            .map(
                              (c) => AdminFilterOption(
                                value: c,
                                label: AppStatic.pretty(c),
                              ),
                            )
                            .toList(),
                        onFilterChanged2: (v) {
                          setState(() => _condition = v);
                          _apply();
                        },
                        filterLabel3: 'Status',
                        filterValue3: _availability,
                        filterItems3: const [
                          AdminFilterOption(
                            value: 'available',
                            label: 'Available',
                          ),
                          AdminFilterOption(
                            value: 'unavailable',
                            label: 'Unavailable',
                          ),
                        ],
                        onFilterChanged3: (v) {
                          setState(() => _availability = v);
                          _apply();
                        },
                        hasActiveFilters: vm.hasActiveFilters,
                        onClear: _clear,
                        onSubmit: _apply,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: vm.isLoading && vm.items.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : vm.error != null && vm.items.isEmpty
                            ? ErrorState(message: vm.error!, onRetry: _apply)
                            : AdminDataTable<AdminItem>(
                                rows: vm.items,
                                loadingMore: vm.isLoading,
                                emptyMessage: 'No listings match your filters.',
                                onRowTap: _openDetail,
                                minWidth: 680,
                                columns: [
                                  AdminDataColumn<AdminItem>(
                                    label: 'Listing',
                                    flex: 3,
                                    render: (i) => AdminCellMain(
                                      title: i.title,
                                      sub: i.category ?? 'Uncategorized',
                                      leading: NetImage(
                                        url: AppStatic.imageUrl(i.imageUrl),
                                        width: 36,
                                        height: 36,
                                        radius: 9,
                                      ),
                                      onTap: () => _openDetail(i),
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
                                    label: 'Condition',
                                    flex: 2,
                                    render: (i) => AdminBadge(status: i.condition),
                                  ),
                                  AdminDataColumn<AdminItem>(
                                    label: 'Rate / Day',
                                    flex: 2,
                                    render: (i) => Text(
                                      i.perDayCharge > 0
                                          ? Fmt.moneyShort(i.perDayCharge)
                                          : 'Free',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: i.perDayCharge > 0
                                            ? scheme.onSurface
                                            : scheme.primary,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminItem>(
                                    label: 'Status',
                                    flex: 2,
                                    render: (i) => AdminBadge(
                                      status: i.isOnLoan
                                          ? 'on_loan'
                                          : (i.isAvailable
                                              ? 'available'
                                              : 'unavailable'),
                                      showDot: true,
                                    ),
                                  ),
                                  AdminDataColumn<AdminItem>(
                                    label: 'Actions',
                                    flex: 2,
                                    alignment: Alignment.centerRight,
                                    render: (i) => AdminRowActionButton(
                                      label: 'View',
                                      icon: Icons.open_in_new_rounded,
                                      onTap: () => _openDetail(i),
                                    ),
                                  ),
                                ],
                                footer: AdminPager(
                                  page: vm.page,
                                  totalPages: (vm.total / vm.limit)
                                      .ceil()
                                      .clamp(1, 1000),
                                  total: vm.total,
                                  label: 'listings',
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
