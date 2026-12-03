import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/admin_request.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_requests_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Admin requests screen: every borrow request with status/search filters,
/// plus the approve / reject admin overrides.
class AdminRequestsScreen extends StatefulWidget {
  const AdminRequestsScreen({super.key});

  @override
  State<AdminRequestsScreen> createState() => _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends State<AdminRequestsScreen> {
  final _search = TextEditingController();
  String? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminRequestsViewModel>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final vm = context.read<AdminRequestsViewModel>();
    await vm.setSearch(_search.text);
    if (!mounted) return;
    await vm.setStatus(_status);
  }

  Future<void> _clear() async {
    setState(() {
      _search.clear();
      _status = null;
    });
    await _apply();
  }

  void _openDetail(AdminRequest r) {
    Navigator.of(context)
        .pushNamed(AdminRoutes.requestDetail, arguments: r.id);
  }

  Future<void> _decide(AdminRequest request, String action) async {
    final verb = action == 'approve' ? 'Approve' : 'Reject';
    final isReject = action == 'reject';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final dialogScheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text('$verb this request?'),
          content: Text(
            '$verb the request for "${request.itemTitle}" by ${request.requesterName}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: isReject
                  ? FilledButton.styleFrom(backgroundColor: dialogScheme.error)
                  : null,
              child: Text(verb),
            ),
          ],
        );
      },
    );
    if (!mounted || ok != true) return;
    final vm = context.read<AdminRequestsViewModel>();
    final updated = action == 'approve'
        ? await vm.approve(request.id)
        : await vm.reject(request.id);
    if (!mounted) return;
    if (updated == null) {
      showSnack(
        context,
        vm.error ?? 'Failed to $action request',
        isError: true,
      );
    } else {
      showSnack(
        context,
        action == 'approve' ? 'Request approved' : 'Request rejected',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminRequestsViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return AdminLayout(
      currentRoute: AdminRoutes.requests,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: 'Requests',
                subtitle: 'Review borrow requests and apply admin overrides',
                badge: vm.total > 0
                    ? AdminBadge(
                        status: 'user',
                        textOverride: '${Fmt.count(vm.total)} requests',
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
                        searchLabel: 'Search by item or requester…',
                        search: _search.text,
                        onSearchChanged: (_) {},
                        filterLabel: 'Status',
                        filterValue: _status,
                        filterItems: const [
                          AdminFilterOption(value: 'pending', label: 'Pending'),
                          AdminFilterOption(
                            value: 'approved',
                            label: 'Approved',
                          ),
                          AdminFilterOption(
                            value: 'rejected',
                            label: 'Rejected',
                          ),
                          AdminFilterOption(
                            value: 'cancelled',
                            label: 'Cancelled',
                          ),
                        ],
                        onFilterChanged: (v) {
                          setState(() => _status = v);
                          _apply();
                        },
                        hasActiveFilters: vm.hasActiveFilters,
                        onClear: _clear,
                        onSubmit: _apply,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: vm.isLoading && vm.requests.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : vm.error != null && vm.requests.isEmpty
                            ? ErrorState(message: vm.error!, onRetry: _apply)
                            : AdminDataTable<AdminRequest>(
                                rows: vm.requests,
                                loadingMore: vm.isLoading,
                                emptyMessage:
                                    'No borrow requests match your filters.',
                                onRowTap: _openDetail,
                                minWidth: 720,
                                columns: [
                                  AdminDataColumn<AdminRequest>(
                                    label: 'Item & requester',
                                    flex: 3,
                                    render: (r) => AdminCellMain(
                                      title: r.itemTitle,
                                      sub: r.requesterName,
                                      onTap: () => _openDetail(r),
                                    ),
                                  ),
                                  AdminDataColumn<AdminRequest>(
                                    label: 'Status',
                                    flex: 2,
                                    render: (r) => AdminBadge(
                                      status: r.status,
                                      showDot: true,
                                    ),
                                  ),
                                  AdminDataColumn<AdminRequest>(
                                    label: 'From',
                                    flex: 2,
                                    render: (r) => Text(
                                      Fmt.day(r.startDate),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminRequest>(
                                    label: 'To',
                                    flex: 2,
                                    render: (r) => Text(
                                      Fmt.day(r.endDate),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminRequest>(
                                    label: 'Actions',
                                    flex: 3,
                                    alignment: Alignment.centerRight,
                                    render: (r) => Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      alignment: WrapAlignment.end,
                                      children: [
                                        if (r.isDecidable) ...[
                                          AdminRowActionButton(
                                            label: 'Approve',
                                            icon: Icons.check_rounded,
                                            color: scheme.primary,
                                            filled: true,
                                            onTap: () => _decide(r, 'approve'),
                                          ),
                                          AdminRowActionButton(
                                            label: 'Reject',
                                            icon: Icons.close_rounded,
                                            color: scheme.error,
                                            filled: true,
                                            onTap: () => _decide(r, 'reject'),
                                          ),
                                        ],
                                        AdminRowActionButton(
                                          label: 'View',
                                          onTap: () => _openDetail(r),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                footer: AdminPager(
                                  page: vm.page,
                                  totalPages: (vm.total / vm.limit)
                                      .ceil()
                                      .clamp(1, 1000),
                                  total: vm.total,
                                  label: 'requests',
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
