import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_loans_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one loan: full record including the handover code.
class AdminLoanDetailScreen extends StatelessWidget {
  const AdminLoanDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as int;
    return AdminLayout(
      currentRoute: AdminRoutes.loans,
      body: AdminGate(child: _LoanDetailBody(id: id)),
    );
  }
}

class _LoanDetailBody extends StatefulWidget {
  final int id;
  const _LoanDetailBody({required this.id});

  @override
  State<_LoanDetailBody> createState() => _LoanDetailBodyState();
}

class _LoanDetailBodyState extends State<_LoanDetailBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminLoansViewModel>().loadLoan(widget.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminLoansViewModel>();
    final loan = vm.selectedLoan;
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return SafeArea(
      child: Column(
        children: [
          AdminPageHeader(
            title: loan == null ? 'Loan' : 'Loan ${Fmt.loanCode(loan.id)}',
            subtitle: loan == null
                ? 'Loading loan…'
                : '${loan.itemTitle} · ${loan.borrowerName} ← ${loan.ownerName}',
            showBack: true,
            badge: loan != null
                ? AdminBadge(status: loan.stage, showDot: true)
                : null,
            trailing: AdminRefreshButton(
              loading: vm.isLoading,
              onPressed: () => vm.loadLoan(widget.id),
            ),
          ),
          Expanded(
            child: loan == null
                ? (vm.error != null
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: () => vm.loadLoan(widget.id),
                      )
                    : const Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 20, pad, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AdminDetailCard(
                              title: 'Parties & status',
                              icon: Icons.library_books_outlined,
                              rows: [
                                AdminDetailRow(
                                  label: 'Item',
                                  value: Text(loan.itemTitle),
                                ),
                                AdminDetailRow(
                                  label: 'Borrower',
                                  value: Text(loan.borrowerName),
                                ),
                                AdminDetailRow(
                                  label: 'Owner',
                                  value: Text(loan.ownerName),
                                ),
                                AdminDetailRow(
                                  label: 'Status',
                                  value: AdminBadge(
                                    status: loan.status,
                                    showDot: true,
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Stage',
                                  value: AdminBadge(
                                    status: loan.stage,
                                    showDot: true,
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Handover code',
                                  value: loan.handoverCode == null
                                      ? const Text('—')
                                      : Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: scheme.primaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                loan.handoverCode!,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 1.5,
                                                  color: scheme.primary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            IconButton(
                                              tooltip: 'Copy handover code',
                                              icon: Icon(
                                                Icons.copy_rounded,
                                                size: 16,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                              onPressed: () {
                                                Clipboard.setData(
                                                  ClipboardData(
                                                    text: loan.handoverCode!,
                                                  ),
                                                );
                                                showSnack(
                                                  context,
                                                  'Handover code copied',
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            AdminDetailCard(
                              title: 'Timeline',
                              icon: Icons.schedule_rounded,
                              rows: [
                                AdminDetailRow(
                                  label: 'Start date',
                                  value: Text(Fmt.day(loan.startDate)),
                                ),
                                AdminDetailRow(
                                  label: 'Due date',
                                  value: Text(Fmt.day(loan.endDate)),
                                ),
                                AdminDetailRow(
                                  label: 'Handed over',
                                  value: Text(
                                    loan.handedOverAt == null
                                        ? '—'
                                        : Fmt.day(
                                            loan.handedOverAt!
                                                .toIso8601String(),
                                          ),
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Returned',
                                  value: Text(
                                    loan.returnedAt == null
                                        ? '—'
                                        : Fmt.day(
                                            loan.returnedAt!.toIso8601String(),
                                          ),
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Created',
                                  value: Text(
                                    Fmt.day(
                                      loan.createdAt?.toIso8601String() ?? '',
                                    ),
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
        ],
      ),
    );
  }
}
