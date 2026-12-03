import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_requests_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one borrow request: fields plus approve / reject.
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminRequestsViewModel>().loadRequest(widget.id);
    });
  }

  Future<void> _decide(String action) async {
    final request = context.read<AdminRequestsViewModel>().selectedRequest;
    if (request == null) return;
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
      showSnack(context, vm.error ?? 'Failed to $action request', isError: true);
    } else {
      showSnack(
        context,
        action == 'approve' ? 'Request approved' : 'Request rejected',
      );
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
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return SafeArea(
      child: Column(
        children: [
          AdminPageHeader(
            title: request == null ? 'Request' : 'Request #${request.id}',
            subtitle: request == null
                ? 'Loading request…'
                : '${request.itemTitle} · Requested by ${request.requesterName}',
            showBack: true,
            badge: request != null
                ? AdminBadge(status: request.status, showDot: true)
                : null,
            trailing: AdminRefreshButton(
              loading: vm.isLoading,
              onPressed: () => vm.loadRequest(widget.id),
            ),
          ),
          Expanded(
            child: request == null
                ? (vm.error != null
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: () => vm.loadRequest(widget.id),
                      )
                    : const Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 20, pad, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AdminDetailCard(
                              title: 'Borrow request details',
                              icon: Icons.request_quote_outlined,
                              rows: [
                                AdminDetailRow(
                                  label: 'Item',
                                  value: Text(request.itemTitle),
                                ),
                                AdminDetailRow(
                                  label: 'Requester',
                                  value: Text(request.requesterName),
                                ),
                                AdminDetailRow(
                                  label: 'Status',
                                  value: AdminBadge(
                                    status: request.status,
                                    showDot: true,
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Borrow period',
                                  value: Text(
                                    '${Fmt.day(request.startDate)} → ${Fmt.day(request.endDate)} '
                                    '(${Fmt.daysText(Fmt.totalDays(request.startDate, request.endDate))})',
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Message',
                                  value: Text(
                                    (request.message == null ||
                                            request.message!.trim().isEmpty)
                                        ? '—'
                                        : request.message!,
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Submitted',
                                  value: Text(
                                    Fmt.day(
                                      request.createdAt?.toIso8601String() ?? '',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: decidable
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          'Admin override',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: scheme.onSurface,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Approve or reject this pending borrow request directly.',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: SizedBox(
                                                height: 48,
                                                child: FilledButton.icon(
                                                  onPressed: vm.isLoading
                                                      ? null
                                                      : () => _decide('approve'),
                                                  style: FilledButton.styleFrom(
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        12,
                                                      ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.check_rounded,
                                                    size: 18,
                                                  ),
                                                  label: const Text(
                                                    'Approve request',
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: SizedBox(
                                                height: 48,
                                                child: OutlinedButton.icon(
                                                  onPressed: vm.isLoading
                                                      ? null
                                                      : () => _decide('reject'),
                                                  style: OutlinedButton.styleFrom(
                                                    minimumSize:
                                                        const Size(0, 48),
                                                    foregroundColor:
                                                        scheme.error,
                                                    side: BorderSide(
                                                      color: scheme.error
                                                          .withValues(
                                                        alpha: 0.6,
                                                      ),
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        12,
                                                      ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                    size: 18,
                                                  ),
                                                  label: const Text(
                                                    'Reject request',
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    )
                                  : Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline_rounded,
                                          size: 18,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'A decision has already been recorded for this request.',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
