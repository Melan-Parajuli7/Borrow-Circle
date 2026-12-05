import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../utils/format.dart';
import '../../core/constants/app_static.dart';
import '../widgets/app_widgets.dart';
import '../widgets/trust_dispute_widgets.dart';
import '../../data/models/loan_model.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/review_viewmodel.dart';
import './handover_screen.dart';
import './return_item_screen.dart';
import './review_screen.dart';
import './loan_chat_page.dart';
import '../utils/receipt_export_service.dart';

/// "Active loans" screen.
class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  int _tab = 0; // 0 = all active, 1 = borrowing, 2 = lending

  Future<void> _refresh() async {
    await context.read<LoanViewModel>().load();
    if (mounted) await context.read<ReviewViewModel>().loadGiven();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loanViewModel = context.watch<LoanViewModel>();
    final authViewModel = context.watch<AuthViewModel>();
    final me = authViewModel.user?.id ?? 0;

    final borrowing = loanViewModel.activeBorrowing;
    final lending = loanViewModel.activeLending;
    final active = _tab == 0
        ? [...borrowing, ...lending]
        : (_tab == 1 ? borrowing : lending);
    final completed = _tab == 0
        ? [
            ...loanViewModel.completedBorrowing,
            ...loanViewModel.completedLending,
          ]
        : (_tab == 1
              ? loanViewModel.completedBorrowing
              : loanViewModel.completedLending);

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Active loans', showBack: false),
          Expanded(
            child:
                loanViewModel.isLoading &&
                    loanViewModel.borrowing.isEmpty &&
                    loanViewModel.lending.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : loanViewModel.error != null &&
                      loanViewModel.borrowing.isEmpty &&
                      loanViewModel.lending.isEmpty
                ? ErrorState(
                    message: loanViewModel.error!,
                    onRetry: loanViewModel.load,
                  )
                : RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCard(
                                label: 'Borrowing',
                                count: borrowing.length,
                                sub: 'Items you hold',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _SummaryCard(
                                label: 'Lending',
                                count: lending.length,
                                sub: 'Items you lent out',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SegmentedTabs(
                          labels: const ['All active', 'Borrowing', 'Lending'],
                          selected: _tab,
                          onChanged: (i) => setState(() => _tab = i),
                        ),
                        const SizedBox(height: 16),
                        if (active.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 30),
                            child: EmptyState(
                              icon: Icons.repeat,
                              title: 'No active loans',
                              message: 'Approved requests turn into loans after the handover.',
                            ),
                          )
                        else
                          for (final loan in active) ...[
                            LoanCard(loan: loan, myId: me),
                            const SizedBox(height: 14),
                          ],
                        if (completed.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Completed',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final loan in completed) ...[
                            LoanCard(loan: loan, myId: me),
                            const SizedBox(height: 14),
                          ],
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

/// One-line money summary of a loan: what the borrower paid and what is left.
///
/// The colour answers the only question a card needs to answer at a glance:
/// green = settled, amber = still owed, teal = released.
class _ChargesLine extends StatelessWidget {
  final double depositAmount;
  final double insuranceAmount;
  final double rentalTotal;
  final bool depositPaid;
  final bool insurancePaid;
  final bool rentalPaid;
  final bool depositRefunded;
  final bool isReturned;

  const _ChargesLine({
    required this.depositAmount,
    required this.insuranceAmount,
    required this.rentalTotal,
    required this.depositPaid,
    required this.insurancePaid,
    required this.rentalPaid,
    required this.depositRefunded,
    required this.isReturned,
  });

  /// Every amount on the card, as the parts a card can name in one line.
  /// A part left at 0 is skipped, so a rent-free loan never mentions rent.
  String _parts() {
    final parts = <String>[
      if (depositAmount > 0)
        'deposit ${Fmt.moneyShort(depositAmount)}'
            '${depositRefunded ? ' refunded' : (depositPaid ? ' paid' : '')}',
      if (rentalTotal > 0) 'rent ${Fmt.moneyShort(rentalTotal)}',
      if (insuranceAmount > 0) 'insurance ${Fmt.moneyShort(insuranceAmount)}',
    ];
    return parts.isEmpty ? 'no charges' : parts.join(' \u00b7 ');
  }

  (String, Color, Color) _lookup(ColorScheme scheme) {
    final total = depositAmount + rentalTotal + insuranceAmount;
    final outstanding =
        (depositPaid ? 0 : depositAmount) +
        (insurancePaid ? 0 : insuranceAmount) +
        (rentalPaid ? 0 : rentalTotal);

    if (isReturned) {
      if (depositRefunded) {
        return (
          _parts(),
          scheme.secondaryContainer,
          scheme.secondary,
        );
      }
      if (depositAmount > 0) {
        return (
          'Deposit ${Fmt.moneyShort(depositAmount)} pending refund',
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        );
      }
      return (_parts(), scheme.secondaryContainer, scheme.secondary);
    }
    if (outstanding > 0) {
      return (
        'Still to pay ${Fmt.moneyShort(outstanding)} of ${Fmt.moneyShort(total)}',
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      );
    }
    return (
      total > 0
          ? 'All charges paid \u00b7 ${Fmt.moneyShort(total)}'
          : 'No charges on this loan',
      scheme.primaryContainer,
      scheme.primary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (text, bg, fg) = _lookup(scheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 16, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final int count;
  final String sub;
  const _SummaryCard({
    required this.label,
    required this.count,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: scheme.primary, fontSize: 16)),
          const SizedBox(height: 4),
          Text(
            count.toString().padLeft(2, '0'),
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(sub, style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// One loan card. Also used by the "Borrowing history" screen.
class LoanCard extends StatelessWidget {
  final LoanModel loan;
  final int myId;
  const LoanCard({super.key, required this.loan, required this.myId});

  bool get _iAmOwner => loan.ownerId == myId;

  (String, String) get _chip {
    switch (loan.stage) {
      case 'awaiting_handover':
        return ('awaiting_handover', 'Awaiting handover');
      case 'overdue':
        return ('overdue', 'Overdue');
      case 'returned':
        return ('returned', 'Returned');
      default:
        final left = Fmt.daysLeft(loan.endDate);
        return (
          'on_loan',
          left <= 0
              ? 'Due today'
              : (left == 1 ? '1 day left' : '$left days left'),
        );
    }
  }

  double get _progress {
    final s = Fmt.parseDay(loan.startDate);
    final e = Fmt.parseDay(loan.endDate);
    if (s == null || e == null) return 0;
    final total = e.difference(s).inDays + 1;
    final used = Fmt.today().difference(s).inDays + 1;
    return (used / total).clamp(0.0, 1.0);
  }

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Future<void> _showReceipt(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Digital return certificate'),
        content: SingleChildScrollView(
          child: Text(
            ReceiptExportService.receiptText(loan),
            style: const TextStyle(height: 1.5),
          ),
        ),
        actions: [
          FilledButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              await ReceiptExportService.downloadReturnPdfWithFeedback(
                context,
                loan,
              );
            },
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Download PDF'),
          ),
          TextButton(
            onPressed: () async {
              await ReceiptExportService.copy(loan);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                showSnack(context, 'Receipt copied to clipboard');
              }
            },
            child: const Text('Copy receipt'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reviewViewModel = context.watch<ReviewViewModel>();
    final (chipStatus, chipText) = _chip;
    final other = _iAmOwner ? loan.borrowerName : loan.ownerName;
    final reviewed = reviewViewModel.reviewedLoanIds.contains(loan.id);

    Widget? action;
    if (loan.awaitingHandover) {
      action = PrimaryButton(
        text: _iAmOwner ? 'Show handover code' : 'Confirm handover',
        icon: _iAmOwner ? Icons.qr_code_2 : Icons.qr_code_scanner,
        onPressed: () => _open(context, HandoverScreen(loanId: loan.id)),
      );
    } else if (loan.isOut) {
      action = _iAmOwner
          ? PrimaryButton(
              text: 'Confirm return',
              icon: Icons.repeat,
              onPressed: () => _open(context, ReturnItemScreen(loan: loan)),
            )
          : OutlinedButton(
              onPressed: () => _open(context, ReturnItemScreen(loan: loan)),
              child: const Text('How to return'),
            );
    } else if (loan.isReturned) {
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!reviewed) ...[
            OutlinedButton(
              onPressed: () => _open(context, ReviewScreen(loan: loan)),
              child: const Text('Leave a review'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: () {
              Navigator.popUntil(context, (route) => route.isFirst);
              AppNav.tabIndex.value = 0;
            },
            icon: const Icon(Icons.replay),
            label: const Text('Borrow again'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showReceipt(context),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text(
                    'Receipt',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () =>
                      ReceiptExportService.downloadReturnPdfWithFeedback(
                        context,
                        loan,
                      ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text(
                    'Download PDF',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    final canMessage =
        (loan.isOut || loan.awaitingHandover) &&
        loan.borrowerId != 0 &&
        loan.ownerId != 0;
    final messageButton = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: () async {
        final vm = context.read<ConversationViewModel>();
        final conv = await vm.startLoanConversation(loan.id);
        if (!context.mounted) return;
        if (conv == null) {
          showSnack(
            context,
            vm.error ?? 'Could not open this conversation',
            isError: true,
          );
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LoanChatPage(conversation: conv, loan: loan),
          ),
        );
      },
      icon: const Icon(Icons.message_outlined, size: 18),
      label: const Text('Message', maxLines: 1, softWrap: false),
    );

    /// Deposit / insurance summary shown on every card that carries charges.
    final chargesLine = loan.hasCharges
        ? _ChargesLine(
            depositAmount: loan.depositAmount,
            insuranceAmount: loan.insuranceAmount,
            rentalTotal: loan.rentalTotal,
            depositPaid: loan.depositPaid,
            insurancePaid: loan.insurancePaid,
            rentalPaid: loan.rentalPaid,
            depositRefunded: loan.depositRefunded,
            isReturned: loan.isReturned,
          )
        : null;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PillTag(
                text: _iAmOwner ? 'Lending' : 'Borrowing',
                icon: _iAmOwner ? Icons.north_east : Icons.south_west,
              ),
              StatusChip(status: chipStatus, textOverride: chipText),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              NetImage(
                url: AppStatic.imageUrl(loan.itemImage),
                width: 84,
                height: 84,
                radius: 16,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.itemTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          color: scheme.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            other,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_iAmOwner ? 'You\u2019re lending' : 'Borrowing'} \u00b7 ${Fmt.range(loan.startDate, loan.endDate)}',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (loan.isOut) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 7,
                backgroundColor: scheme.surfaceContainer,
                color: loan.isOverdue ? scheme.error : scheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Return by ${Fmt.dayWithWeekday(loan.endDate)}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (loan.lateDays > 0 || loan.lateFee > 0) ...[
              const SizedBox(height: 6),
              Text(
                loan.depositForfeited
                    ? 'Overdue ${loan.lateDays}d · Fee ${Fmt.money(loan.lateFee)} · Deposit forfeited'
                    : 'Overdue ${loan.lateDays}d · Accrued late fee ${Fmt.money(loan.lateFee)}',
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ],
          if (chargesLine != null) ...[const SizedBox(height: 12), chargesLine],
          if (loan.awaitingHandover && canMessage && action != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(flex: 2, child: messageButton),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: action),
              ],
            ),
          ] else ...[
            if (canMessage) ...[
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: messageButton),
            ],
            if (action != null) ...[const SizedBox(height: 14), action],
          ],
          if (loan.isOut) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showDisputeSheet(context, loan),
                icon: Icon(
                  Icons.report_problem_outlined,
                  size: 16,
                  color: scheme.error,
                ),
                label: Text(
                  'Report issue / dispute',
                  style: TextStyle(color: scheme.error, fontSize: 13),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
