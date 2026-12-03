import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_loans_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one loan: full record including the handover code. Mirrors the
/// React `/loans/:id` page (read-only for admins).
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
    context.read<AdminLoansViewModel>().loadLoan(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminLoansViewModel>();
    final loan = vm.selectedLoan;
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Loan', showBack: true),
          Expanded(
            child: loan == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Loan ${loan.id}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${loan.itemTitle} · ${loan.borrowerName} ← ${loan.ownerName}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Item',
                              value: Text(
                                loan.itemTitle,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Borrower',
                              value: Text(
                                loan.borrowerName,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Owner',
                              value: Text(
                                loan.ownerName,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Status',
                              value: AdminBadge(status: loan.status),
                            ),
                            AdminDetailRow(
                              label: 'Stage',
                              value: AdminBadge(status: loan.stage),
                            ),
                            AdminDetailRow(
                              label: 'From',
                              value: Text(
                                Fmt.day(loan.startDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Due',
                              value: Text(
                                Fmt.day(loan.endDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Handover code',
                              value: Text(
                                loan.handoverCode ?? '—',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Handed over',
                              value: Text(
                                loan.handedOverAt == null
                                    ? '—'
                                    : '${Fmt.day(loan.handedOverAt!.toIso8601String())}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Returned',
                              value: Text(
                                loan.returnedAt == null
                                    ? '—'
                                    : '${Fmt.day(loan.returnedAt!.toIso8601String())}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Created',
                              value: Text(
                                Fmt.day(loan.createdAt?.toIso8601String() ?? ''),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
