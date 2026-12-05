import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../utils/format.dart';
import '../utils/receipt_export_service.dart';
import '../../core/constants/app_static.dart';
import '../widgets/app_widgets.dart';
import '../widgets/trust_dispute_widgets.dart';
import '../../data/models/loan_model.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/community_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import './review_screen.dart';

/// Return confirmation.
///
/// - OWNER ticks the checklist and confirms the item came back.
/// - BORROWER only sees how to return it (the backend lets the owner confirm).
class ReturnItemScreen extends StatefulWidget {
  final LoanModel loan;
  const ReturnItemScreen({super.key, required this.loan});

  @override
  State<ReturnItemScreen> createState() => _ReturnItemScreenState();
}

class _ReturnItemScreenState extends State<ReturnItemScreen> {
  final List<bool> _checks = [false, false, false];
  final List<XFile> _returnPhotos = [];
  final _returnNote = TextEditingController();

  static const _labels = [
    'All parts and accessories are included',
    'No damage and everything works',
    'Item handed back to the owner',
  ];

  @override
  void dispose() {
    _returnNote.dispose();
    super.dispose();
  }

  Future<void> _pickReturnPhoto() async {
    if (_returnPhotos.length >= 3) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null && mounted) {
      setState(() => _returnPhotos.add(picked));
    }
  }

  /// Releases the deposit by hand. The return normally refunds it on its own,
  /// so this is the escape hatch for a loan that closed before the money moved
  /// (e.g. the backend was mid-migration when the loan was finished).
  Future<void> _refundDeposit(LoanModel loan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Refund the deposit?'),
        content: Text(
          '${Fmt.money(loan.depositAmount)} goes back to ${loan.borrowerName}. '
          'Do this once you are sure the item is back and in good shape.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Refund'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final vm = context.read<LoanViewModel>();
    final updated = await vm.refundDeposit(loan.id);
    if (!mounted) return;
    if (updated != null) {
      showSnack(
        context,
        'Deposit of ${Fmt.money(updated.depositAmount)} refunded.',
      );
    } else {
      showSnack(
        context,
        vm.actionError ?? 'Could not refund the deposit',
        isError: true,
      );
    }
  }

  Future<void> _confirm() async {
    if (_returnPhotos.isNotEmpty) {
      try {
        await context.read<CommunityViewModel>().uploadReturnPhoto(
          widget.loan.id,
          _returnPhotos.first.path,
        );
      } catch (_) {}
      if (!mounted) return;
    }
    final loanViewModel = context.read<LoanViewModel>();
    final updated = await loanViewModel.returnLoan(widget.loan.id);
    if (!mounted) return;
    if (updated != null) {
      // The deposit is released automatically when the loan is closed, so the
      // owner and the borrower both get a straight answer on the money.
      final refunded = updated.depositRefunded;
      final message = refunded
          ? 'Item returned. Deposit of ${Fmt.money(updated.depositAmount)} refunded '
                'to ${updated.depositMethod != null ? 'the ${AppStatic.pretty(updated.depositMethod!)}' : 'the chosen'} method.'
          : 'Item returned. The circle is closed!';
      showSnack(context, message);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ReviewScreen(loan: updated)),
      );
    } else {
      showSnack(
        context,
        loanViewModel.actionError ?? 'Could not confirm the return',
        isError: true,
      );
    }
  }

  /// The money side of the loan: deposit, rent and insurance, plus what comes
  /// back.
  ///
  /// Before the return: the deposit is a live hold, the rent is what the owner
  /// earns and the insurance is spent.
  /// After the return: the deposit is refunded (the backend does this in the
  /// same transaction that closes the loan), so both sides see the same truth.
  Widget _depositCard(LoanModel loan, bool isOwner, bool busy) {
    final returned = loan.isReturned;
    final scheme = Theme.of(context).colorScheme;
    final refunded = loan.depositRefunded;
    // A loan that came back without a paid deposit has nothing to release.
    final refundPending = returned && !refunded && loan.depositPaid;
    // "money back" reads green, "money still held" reads amber
    final (bg, fg) = refunded
        ? (scheme.secondaryContainer, scheme.onSecondaryContainer)
        : (scheme.tertiaryContainer, scheme.onTertiaryContainer);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                returned
                    ? (refunded ? Icons.check_circle : Icons.schedule)
                    : Icons.shield_outlined,
                color: returned ? fg : scheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  returned ? 'Money summary' : 'Deposit, rent & insurance',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          if (returned) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    refunded
                        ? 'Refunded: ${Fmt.money(loan.depositAmount)}'
                        : 'Refund pending',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    refunded
                        ? [
                            'Paid with ${AppStatic.pretty(loan.depositMethod ?? 'wallet')}',
                            if (loan.depositRefundedAt != null)
                              '· back ${Fmt.ago(loan.depositRefundedAt)}',
                            if (loan.refundReference != null)
                              '· ref ${loan.refundReference}',
                          ].join(' ')
                        : 'The owner or an admin can release it from the loan '
                              'details if something still has to be sorted out.',
                    style: TextStyle(fontSize: 13, color: fg, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          MoneyRow(
            label: 'Deposit (refundable)',
            subtitle: returned && refunded
                ? 'Back with ${loan.borrowerName}'
                : 'Released once the return is confirmed',
            amount: loan.depositAmount,
            amountColor: returned && refunded ? scheme.secondary : null,
          ),
          if (loan.rentalTotal > 0)
            MoneyRow(
              label: 'Rent',
              subtitle: loan.perDayCharge > 0 && loan.rentalDays > 0
                  ? '${Fmt.money(loan.perDayCharge)}/day \u00d7 '
                        '${Fmt.daysText(loan.rentalDays)} \u00b7 not refunded'
                  : 'Consumed by the loan \u00b7 not refunded',
              amount: loan.rentalTotal,
              amountColor: loan.rentalPaid ? scheme.secondary : null,
            ),
          MoneyRow(
            label: 'Insurance',
            subtitle: 'Consumed by the loan \u00b7 not refunded',
            amount: loan.insuranceAmount,
            amountColor: loan.insurancePaid ? scheme.secondary : null,
          ),
          const Divider(height: 20),
          MoneyRow(
            label: 'Total',
            subtitle: loan.chargesSettled
                ? 'Everything is settled \u00b7 only the deposit comes back'
                : '${Fmt.money(loan.amountDue)} still outstanding',
            amount: loan.totalCharges,
            emphasize: true,
          ),
          if (refundPending)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _refundDeposit(loan),
                  icon: const Icon(Icons.undo, size: 18),
                  label: const Text('Refund the deposit'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loan = widget.loan;
    final authViewModel = context.watch<AuthViewModel>();
    final me = authViewModel.user?.id;
    final isOwner = me == loan.ownerId;
    final loanViewModel = context.watch<LoanViewModel>();
    final busy = loanViewModel.isBusy;
    final left = Fmt.daysLeft(loan.endDate);
    final dueText = left < 0
        ? 'Overdue since ${Fmt.day(loan.endDate)}'
        : (left == 0 ? 'Due today' : 'Due ${Fmt.dayWithWeekday(loan.endDate)}');

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Return your item'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PillTag(
                      text: 'Loan \u00b7 ${Fmt.loanCode(loan.id)}',
                      icon: Icons.repeat,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Closing the circle.',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isOwner
                          ? 'Check the item with ${loan.borrowerName}, then confirm it is back.'
                          : 'Return the item to ${loan.ownerName}. They will confirm the return in their app.',
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.4,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Row(
                        children: [
                          NetImage(
                            url: AppStatic.imageUrl(loan.itemImage),
                            width: 76,
                            height: 76,
                            radius: 14,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  loan.itemTitle,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  dueText,
                                  style: TextStyle(
                                    color: left < 0
                                        ? scheme.error
                                        : scheme.onSurfaceVariant,
                                    fontWeight: left < 0
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (loan.lateDays > 0 || loan.lateFee > 0 || loan.depositForfeited) ...[
                      InfoBanner(
                        icon: Icons.warning_amber_rounded,
                        text: loan.depositForfeited
                            ? 'Overdue ${loan.lateDays}d (late fee ${Fmt.money(loan.lateFee)}). Deposit forfeited per overdue policy.'
                            : 'Overdue ${loan.lateDays}d · estimated late fee ${Fmt.money(loan.lateFee)} (3+ overdue days forfeit deposit).',
                        bg: scheme.errorContainer,
                        fg: scheme.onErrorContainer,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (loan.hasCharges) ...[
                      _depositCard(loan, isOwner, busy),
                      const SizedBox(height: 22),
                    ],
                    if (isOwner) ...[
                      Text(
                        'Before you confirm',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (var i = 0; i < _labels.length; i++)
                        InkWell(
                          onTap: () => setState(() => _checks[i] = !_checks[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _checks[i],
                                  activeColor: scheme.primary,
                                  onChanged: (v) =>
                                      setState(() => _checks[i] = v ?? false),
                                ),
                                Expanded(
                                  child: Text(
                                    _labels[i],
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                                ],
                              ),
                            ),
                          ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Text(
                            'Return photo',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Optional',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (var i = 0; i < _returnPhotos.length; i++) ...[
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.file(
                                    File(_returnPhotos[i].path),
                                    width: 84,
                                    height: 84,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: InkWell(
                                    onTap: () => setState(
                                      () => _returnPhotos.removeAt(i),
                                    ),
                                    child: CircleAvatar(
                                      radius: 11,
                                      backgroundColor: scheme.surface
                                          .withValues(alpha: 0.9),
                                      child: Icon(
                                        Icons.close,
                                        size: 14,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 10),
                          ],
                          if (_returnPhotos.length < 3)
                            InkWell(
                              onTap: _pickReturnPhoto,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: scheme.outline),
                                  color: scheme.surfaceContainer,
                                ),
                                child: Icon(
                                  Icons.photo_camera_outlined,
                                  color: scheme.primary,
                                  size: 28,
                                ),
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _returnPhotos.isEmpty
                                  ? 'Add a quick condition photo if helpful.'
                                  : '${_returnPhotos.length} photo${_returnPhotos.length == 1 ? '' : 's'} added',
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        controller: _returnNote,
                        label: 'Return note (optional)',
                        hint: 'All parts returned. Thanks for sharing!',
                        maxLines: 3,
                      ),
                    ] else
                      const InfoBanner(
                        icon: Icons.info_outline,
                        text: 'Meet the owner, hand the item back and let them confirm the return. Then you can leave a review.',
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => showDisputeSheet(context, loan),
                        icon: Icon(
                          Icons.report_problem_outlined,
                          size: 18,
                          color: scheme.error,
                        ),
                        label: Text(
                          'Report damage / not returned',
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: loan.isReturned
                  ? PrimaryButton(
                      text: 'Download return PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      onPressed: () =>
                          ReceiptExportService.downloadReturnPdfWithFeedback(
                            context,
                            loan,
                          ),
                    )
                  : isOwner
                  ? PrimaryButton(
                      text: 'Confirm return',
                      icon: Icons.check,
                      isLoading: busy,
                      onPressed: _checks.every((c) => c) ? _confirm : null,
                    )
                  : PrimaryButton(
                      text: 'Got it',
                      onPressed: () => Navigator.pop(context),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
