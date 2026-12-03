import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_static.dart';
import '../../../core/constants/colors.dart';
import '../../../data/models/admin_item.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../viewmodels/admin_items_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Admin items screen: every listing with search and filters, plus delete.
/// Mirrors the React `/items` page.
class AdminItemsScreen extends StatefulWidget {
  const AdminItemsScreen({super.key});

  @override
  State<AdminItemsScreen> createState() => _AdminItemsScreenState();
}

class _AdminItemsScreenState extends State<AdminItemsScreen> {
  final _search = TextEditingController();
  String? _category;
  String? _condition;
  bool? _available;
  int? _ownerId;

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
      available: _available,
      ownerId: _ownerId,
    );
  }

  Future<void> _clear() async {
    setState(() {
      _search.clear();
      _category = null;
      _condition = null;
      _available = null;
      _ownerId = null;
    });
    await context.read<AdminItemsViewModel>().clearFilters();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminItemsViewModel>();

    return AdminLayout(
      currentRoute: AdminRoutes.items,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Items', showBack: false),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AdminFilterBar(
                  controller: _search,
                  searchLabel: 'Search listings',
                  search: _search.text,
                  onSearchChanged: (t) => _search.text = t,
                  filterLabel: 'Category',
                  filterValue: _category,
                  filterItems: AppStatic.categories
                      .map((c) => AdminFilterOption(value: c, label: c))
                      .toList(),
                  onFilterChanged: (v) => setState(() => _category = v),
                  onSubmit: _apply,
                ),
              ),
              Expanded(
                child: vm.isLoading && vm.items.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.items.isEmpty
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: _apply,
                      )
                    : Column(
                        children: [
                          AdminDataTable<AdminItem>(
                            rows: vm.items,
                            loadingMore: vm.isLoadingMore,
                            columns: [
                              AdminDataColumn<AdminItem>(
                                label: 'Title',
                                render: (i) => _CellMain(
                                  context,
                                  i.title,
                                  sub: i.category ?? '—',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed(
                                        AdminRoutes.itemDetail,
                                        arguments: i.id,
                                      ),
                                ),
                              ),
                              AdminDataColumn<AdminItem>(
                                label: 'Owner',
                                render: (i) => Text(
                                  i.ownerName,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminItem>(
                                label: 'Condition',
                                render: (i) =>
                                    Text(AppStatic.pretty(i.condition),
                                        style: const TextStyle(fontSize: 13)),
                              ),
                              AdminDataColumn<AdminItem>(
                                label: 'Status',
                                render: (i) => AdminBadge(
                                  status: i.isAvailable ? 'available' : 'unavailable',
                                ),
                              ),
                              AdminDataColumn<AdminItem>(
                                label: 'Actions',
                                render: (i) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => Navigator.of(context)
                                          .pushNamed(
                                            AdminRoutes.itemDetail,
                                            arguments: i.id,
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
                            onPageChanged: (p) async {
                              await vm.load();
                              for (var i = 1; i < p && vm.hasMore; i++) {
                                await vm.loadMore();
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _clear,
                              child: const Text('Clear filters'),
                            ),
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
          'Page $page of $totalPages  ·  $total listings',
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
