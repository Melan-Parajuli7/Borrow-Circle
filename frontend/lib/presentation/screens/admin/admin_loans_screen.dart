import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_loan.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_loans_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Admin loans screen: every loan with status/stage/search filters. Mirrors
/// the React `/loans` page (read-only for admins).
class AdminLoansScreen extends StatefulWidget {
  const AdminLoansScreen({super.key});

  @override
  State<AdminLoansScreen> createState() => _AdminLoansScreenState();
}

class _AdminLoansScreenState extends State<AdminLoansScreen> {
  final _search = TextEditingController();
  String? _status;
  String? _stage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminLoansViewModel>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final vm = context.read<AdminLoansViewModel>();
    await vm.applyFilters(
      status: _status,
      stage: _stage,
      search: _search.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminLoansViewModel>();

    return AdminLayout(
      currentRoute: AdminRoutes.loans,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Loans', showBack: false),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AdminFilterBar(
                  controller: _search,
                  searchLabel: 'Search loans',
                  search: _search.text,
                  onSearchChanged: (t) => _search.text = t,
                  filterLabel: 'Status',
                  filterValue: _status,
                  filterItems: const [
                    AdminFilterOption(value: 'active', label: 'Active'),
                    AdminFilterOption(value: 'overdue', label: 'Overdue'),
                    AdminFilterOption(value: 'returned', label: 'Returned'),
                  ],
                  onFilterChanged: (v) => setState(() => _status = v),
                  filterLabel2: 'Stage',
                  filterValue2: _stage,
                  filterItems2: const [
                    AdminFilterOption(
                        value: 'awaiting_handover', label: 'Awaiting handover'),
                    AdminFilterOption(value: 'on_loan', label: 'On loan'),
                    AdminFilterOption(value: 'overdue', label: 'Overdue'),
                    AdminFilterOption(value: 'returned', label: 'Returned'),
                  ],
                  onFilterChanged2: (v) => setState(() => _stage = v),
                  onSubmit: _apply,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: vm.isLoading && vm.loans.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.loans.isEmpty
                    ? ErrorState(message: vm.error!, onRetry: _apply)
                    : Column(
                        children: [
                          AdminDataTable<AdminLoan>(
                            rows: vm.loans,
                            loadingMore: vm.isLoadingMore,
                            columns: [
                              AdminDataColumn<AdminLoan>(
                                label: 'Item',
                                render: (l) => _CellMain(
                                  context,
                                  l.itemTitle,
                                  sub: l.borrowerName,
                                  onTap: () => Navigator.of(context)
                                      .pushNamed(
                                        AdminRoutes.loanDetail,
                                        arguments: l.id,
                                      ),
                                ),
                              ),
                              AdminDataColumn<AdminLoan>(
                                label: 'Owner',
                                render: (l) => Text(
                                  l.ownerName,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminLoan>(
                                label: 'Stage',
                                render: (l) => AdminBadge(status: l.stage),
                              ),
                              AdminDataColumn<AdminLoan>(
                                label: 'Status',
                                render: (l) => AdminBadge(status: l.status),
                              ),
                              AdminDataColumn<AdminLoan>(
                                label: 'Created',
                                render: (l) => Text(
                                  Fmt.day(l.createdAt?.toIso8601String() ?? ''),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminLoan>(
                                label: 'Actions',
                                render: (l) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => Navigator.of(context)
                                          .pushNamed(
                                            AdminRoutes.loanDetail,
                                            arguments: l.id,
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
                            label: 'loans',
                            onPageChanged: (p) async {
                              await vm.load();
                              for (var i = 1; i < p && vm.hasMore; i++) {
                                await vm.loadMore();
                              }
                            },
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
  final String label;
  final ValueChanged<int> onPageChanged;

  const _Pager({
    required this.page,
    required this.totalPages,
    required this.total,
    this.label = 'records',
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          'Page $page of $totalPages  ·  $total $label',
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
