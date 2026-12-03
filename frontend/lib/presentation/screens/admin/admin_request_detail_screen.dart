import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_requests_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one borrow request: fields plus approve / reject. Mirrors the
/// React `/requests/:id` page.
class AdminRequestDetailScreen extends StatelessWidget {
  const AdminRequestDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as int;
    return AdminLayout(
      currentRoute: AdminRoutes.requests,
      body: AdminGate(child: _RequestDetailBody(id: id)),
    );
  }
}

class _RequestDetailBody extends StatefulWidget {
  final int id;
  const _RequestDetailBody({required this.id});

  @override
  State<_RequestDetailBody> createState() => _RequestDetailBodyState();
}

class _RequestDetailBodyState extends State<_RequestDetailBody> {
  @override
  void initState() {
    super.initState();
    context.read<AdminRequestsViewModel>().loadRequest(widget.id);
  }

  Future<void> _decide(String action) async {
    final request = context.read<AdminRequestsViewModel>().selectedRequest;
    if (request == null) return;
    final verb = action == 'approve' ? 'Approve' : 'Reject';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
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
            child: Text(verb),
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
      showSnack(context, vm.error ?? 'Failed to $action request', isError: true);
    } else {
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        AdminRoutes.requests,
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminRequestsViewModel>();
    final request = vm.selectedRequest;
    final scheme = Theme.of(context).colorScheme;
    final decidable = request != null && request.isDecidable;

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Request', showBack: true),
          Expanded(
            child: request == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Request ${request.id}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${request.itemTitle} · ${request.requesterName}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Item',
                              value: Text(
                                request.itemTitle,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Requester',
                              value: Text(
                                request.requesterName,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Status',
                              value: AdminBadge(status: request.status),
                            ),
                            AdminDetailRow(
                              label: 'From',
                              value: Text(
                                Fmt.day(request.startDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'To',
                              value: Text(
                                Fmt.day(request.endDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Message',
                              value: Text(
                                request.message ?? '—',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Created',
                              value: Text(
                                Fmt.day(request.createdAt?.toIso8601String() ?? ''),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        if (decidable) ...[
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 56,
                                  child: OutlinedButton(
                                    onPressed: vm.isLoading
                                        ? null
                                        : () => _decide('approve'),
                                    child: const Text('Approve'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: SizedBox(
                                  height: 56,
                                  child: OutlinedButton(
                                    onPressed: vm.isLoading
                                        ? null
                                        : () => _decide('reject'),
                                    child: const Text('Reject'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: OutlinedButton(
                              onPressed: null,
                              child: const Text(
                                'Decision already made',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
