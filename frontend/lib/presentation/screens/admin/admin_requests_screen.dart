import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_request.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_requests_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Admin requests screen: every borrow request with status/search filters,
/// plus the approve / reject admin overrides. Mirrors the React `/requests`
/// page.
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

  Future<void> _decide(AdminRequest request, String action) async {
    final verb = action == 'approve' ? 'approve' : 'reject';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$verb this request?'),
        content: Text(
          '${verb == 'approve' ? 'Approve' : 'Reject'} the request for '
          '"${request.itemTitle}" by ${request.requesterName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(verb == 'approve' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final vm = context.read<AdminRequestsViewModel>();
    final updated = action == 'approve'
        ? await vm.approve(request.id)
        : await vm.reject(request.id);
    if (!mounted) return;
    if (updated == null) {
      showSnack(context, vm.error ?? 'Failed to $verb request', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminRequestsViewModel>();

    return AdminLayout(
      currentRoute: AdminRoutes.requests,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Requests', showBack: false),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AdminFilterBar(
                  controller: _search,
                  searchLabel: 'Search requests',
                  search: _search.text,
                  onSearchChanged: (t) => _search.text = t,
                  filterLabel: 'Status',
                  filterValue: _status,
                  filterItems: const [
                    AdminFilterOption(value: 'pending', label: 'Pending'),
                    AdminFilterOption(value: 'approved', label: 'Approved'),
                    AdminFilterOption(value: 'rejected', label: 'Rejected'),
                    AdminFilterOption(value: 'cancelled', label: 'Cancelled'),
                  ],
                  onFilterChanged: (v) => setState(() => _status = v),
                  onSubmit: _apply,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: vm.isLoading && vm.requests.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.requests.isEmpty
                    ? ErrorState(message: vm.error!, onRetry: _apply)
                    : Column(
                        children: [
                          AdminDataTable<AdminRequest>(
                            rows: vm.requests,
                            loadingMore: vm.isLoadingMore,
                            columns: [
                              AdminDataColumn<AdminRequest>(
                                label: 'Item',
                                render: (r) => _CellMain(
                                  context,
                                  r.itemTitle,
                                  sub: r.requesterName,
                                  onTap: () => Navigator.of(context)
                                      .pushNamed(
                                        AdminRoutes.requestDetail,
                                        arguments: r.id,
                                      ),
                                ),
                              ),
                              AdminDataColumn<AdminRequest>(
                                label: 'Status',
                                render: (r) => AdminBadge(status: r.status),
                              ),
                              AdminDataColumn<AdminRequest>(
                                label: 'From',
                                render: (r) => Text(
                                  Fmt.day(r.startDate),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminRequest>(
                                label: 'To',
                                render: (r) => Text(
                                  Fmt.day(r.endDate),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminRequest>(
                                label: 'Actions',
                                render: (r) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (r.isDecidable) ...[
                                      OutlinedButton(
                                        onPressed: () =>
                                            _decide(r, 'approve'),
                                        child: const Text('Approve'),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton(
                                        onPressed: () =>
                                            _decide(r, 'reject'),
                                        child: const Text('Reject'),
                                      ),
                                    ],
                                    InkWell(
                                      onTap: () => Navigator.of(context)
                                          .pushNamed(
                                            AdminRoutes.requestDetail,
                                            arguments: r.id,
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
          'Page $page of $totalPages  ·  $total requests',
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
