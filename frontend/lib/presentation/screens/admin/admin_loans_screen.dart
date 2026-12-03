import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/admin_loan.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_loans_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Admin loans screen: every loan with status/stage/search filters.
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

  Future<void> _clear() async {
    setState(() {
      _search.clear();
      _status = null;
      _stage = null;
    });
    await context.read<AdminLoansViewModel>().clearFilters();
  }

  void _openDetail(AdminLoan l) {
    Navigator.of(context).pushNamed(AdminRoutes.loanDetail, arguments: l.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminLoansViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return AdminLayout(
      currentRoute: AdminRoutes.loans,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: 'Loans',
                subtitle: 'Track handovers, active borrows, overdue & returned loans',
                badge: vm.total > 0
                    ? AdminBadge(
                        status: 'user',
                        textOverride: '${Fmt.count(vm.total)} loans',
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
                        searchLabel: 'Search by item, borrower or owner…',
                        search: _search.text,
                        onSearchChanged: (_) {},
                        filterLabel: 'Status',
                        filterValue: _status,
                        filterItems: const [
                          AdminFilterOption(value: 'active', label: 'Active'),
                          AdminFilterOption(value: 'overdue', label: 'Overdue'),
                          AdminFilterOption(
                            value: 'returned',
                            label: 'Returned',
                          ),
                        ],
                        onFilterChanged: (v) {
                          setState(() => _status = v);
                          _apply();
                        },
                        filterLabel2: 'Stage',
                        filterValue2: _stage,
                        filterItems2: const [
                          AdminFilterOption(
                            value: 'awaiting_handover',
                            label: 'Awaiting handover',
                          ),
                          AdminFilterOption(value: 'on_loan', label: 'On loan'),
                          AdminFilterOption(value: 'overdue', label: 'Overdue'),
                          AdminFilterOption(
                            value: 'returned',
                            label: 'Returned',
                          ),
                        ],
                        onFilterChanged2: (v) {
                          setState(() => _stage = v);
                          _apply();
                        },
                        hasActiveFilters: vm.hasActiveFilters,
                        onClear: _clear,
                        onSubmit: _apply,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: vm.isLoading && vm.loans.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : vm.error != null && vm.loans.isEmpty
                            ? ErrorState(message: vm.error!, onRetry: _apply)
                            : AdminDataTable<AdminLoan>(
                                rows: vm.loans,
                                loadingMore: vm.isLoading,
                                emptyMessage: 'No loans match your filters.',
                                onRowTap: _openDetail,
                                minWidth: 720,
                                columns: [
                                  AdminDataColumn<AdminLoan>(
                                    label: 'Loan & item',
                                    flex: 3,
                                    render: (l) => AdminCellMain(
                                      title: '${Fmt.loanCode(l.id)} · ${l.itemTitle}',
                                      sub: 'Borrower: ${l.borrowerName}',
                                      onTap: () => _openDetail(l),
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
                                    render: (l) => AdminBadge(
                                      status: l.stage,
                                      showDot: true,
                                    ),
                                  ),
                                  AdminDataColumn<AdminLoan>(
                                    label: 'Status',
                                    flex: 2,
                                    render: (l) => AdminBadge(status: l.status),
                                  ),
                                  AdminDataColumn<AdminLoan>(
                                    label: 'Due date',
                                    flex: 2,
                                    render: (l) => Text(
                                      Fmt.day(l.endDate),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: l.status == 'overdue'
                                            ? scheme.error
                                            : scheme.onSurfaceVariant,
                                        fontWeight: l.status == 'overdue'
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminLoan>(
                                    label: 'Actions',
                                    flex: 2,
                                    alignment: Alignment.centerRight,
                                    render: (l) => AdminRowActionButton(
                                      label: 'View',
                                      icon: Icons.open_in_new_rounded,
                                      onTap: () => _openDetail(l),
                                    ),
                                  ),
                                ],
                                footer: AdminPager(
                                  page: vm.page,
                                  totalPages: (vm.total / vm.limit)
                                      .ceil()
                                      .clamp(1, 1000),
                                  total: vm.total,
                                  label: 'loans',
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
