import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../utils/format.dart';
import '../widgets/app_widgets.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../../data/models/loan_model.dart';
import '../../data/models/loan_charges_model.dart';
import 'handover_screen.dart';

/// Deposit + insurance payment screen.
///
/// Shown right after the loan is created (and from the handover screen
/// whenever the borrower still owes something). The borrower sees:
///
///   * what the item is worth,
///   * the deposit (20% of the value) — refundable when the item comes back,
///   * the rent (per-day charge x days) — what the lender earns,
///   * the insurance (5% of the value per week) — consumed by the loan,
///   * the total, and how much of it is still outstanding.
///
/// The deposit comes first: the insurance and the rent sit on top of a paid
/// deposit.
class DepositInsuranceScreen extends StatefulWidget {
  /// The loan the charges belong to.
  final LoanModel loan;

  /// Creates the payment screen for [loan].
  const DepositInsuranceScreen({super.key, required this.loan});

  @override
  State<DepositInsuranceScreen> createState() => _DepositInsuranceScreenState();
}

class _DepositInsuranceScreenState extends State<DepositInsuranceScreen> {
  LoanCharges? _charges;
  bool _loading = true;
  String? _error;
  String? _method;
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final vm = context.read<LoanViewModel>();
    final charges = await vm.fetchCharges(widget.loan.id);
    if (!mounted) return;
    setState(() {
      _charges = charges;
      _error = charges == null
          ? (vm.actionError ?? 'Could not load the charges')
          : null;
      _loading = false;
    });
  }

  /// Pays whichever charge the borrower has not settled yet: the deposit first,
  /// then the insurance, then the rent (the API enforces the same order).
  Future<void> _pay() async {
    final charges = _charges;
    if (charges == null || _method == null) return;

    // A confirmation step, because every one of these moves money.
    final paysDeposit = charges.canPayDeposit;
    final paysInsurance = !paysDeposit && charges.canPayInsurance;
    // Anything left after the deposit and the insurance is the rent.
    final title = paysDeposit
        ? 'Pay the deposit?'
        : paysInsurance
        ? 'Pay the insurance?'
        : 'Pay the rent?';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(
          paysDeposit
              ? 'You are about to pay ${Fmt.money(charges.depositAmount)} as a '
                    'refundable deposit. It comes back to you once '
                    '${widget.loan.ownerName} confirms the item is returned.'
              : paysInsurance
              ? 'You are about to pay ${Fmt.money(charges.insuranceAmount)} as '
                    'the insurance premium for this loan. This part is not '
                    'refunded.'
              : 'You are about to pay ${Fmt.money(charges.rentalTotal)} for the '
                    '${Fmt.daysText(charges.rentalDays)} of this loan. This part '
                    'is the rent and is not refunded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pay now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _paying = true);
    final vm = context.read<LoanViewModel>();
    final updated =
        paysDeposit
            ? await vm.payDeposit(widget.loan.id, _method!)
            : paysInsurance
            ? await vm.payInsurance(widget.loan.id, _method!)
            : await vm.payRental(widget.loan.id, _method!);
    if (!mounted) return;
    setState(() => _paying = false);

    if (updated == null) {
      showSnack(
        context,
        vm.actionError ?? 'The payment did not go through',
        isError: true,
      );
      return;
    }

    final next = await vm.fetchCharges(widget.loan.id);
    if (!mounted) return;
    setState(() => _charges = next);

    showSnack(
      context,
      paysDeposit
          ? 'Deposit paid. Your hold is secured.'
          : paysInsurance
          ? 'Insurance paid. You are covered for this loan.'
          : 'Rent paid. Nothing else is outstanding.',
    );

    if (next != null && next.amountDue <= 0) {
      // Everything settled: send the borrower back to the handover screen so
      // they can show the code to the owner.
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HandoverScreen(loanId: widget.loan.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loanViewModel = context.watch<LoanViewModel>();
    final loan = widget.loan;
    final charges = _charges;
    final busy = loanViewModel.isBusy || _paying;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Deposit & insurance'),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : (_error != null || charges == null)
                  ? ErrorState(message: _error ?? 'Not found', onRetry: _load)
                  : _body(loan, charges),
            ),
            if (!_loading && charges != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: charges.amountDue <= 0
                    ? PrimaryButton(
                        text: 'All settled',
                        icon: Icons.check,
                        onPressed: () => Navigator.pop(context, charges),
                      )
                    : PrimaryButton(
                        text: charges.canPayDeposit
                            ? 'Pay deposit \u00b7 ${Fmt.money(charges.depositAmount)}'
                            : charges.canPayInsurance
                            ? 'Pay insurance \u00b7 ${Fmt.money(charges.insuranceAmount)}'
                            : 'Pay rent \u00b7 ${Fmt.money(charges.rentalTotal)}',
                        icon: Icons.lock_outline,
                        isLoading: busy,
                        onPressed:
                            (charges.canPayDeposit ||
                                    charges.canPayInsurance ||
                                    charges.canPayRental) &&
                                _method != null
                            ? _pay
                            : null,
                      ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(LoanModel loan, LoanCharges charges) {
    final scheme = Theme.of(context).colorScheme;
    final weeks =
        (charges.insuranceAmount > 0 && charges.itemValue > 0
                ? (charges.insuranceAmount / (charges.itemValue * 0.05)).ceil()
                : 1)
            .clamp(1, 99);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        PillTag(
          text: 'Loan \u00b7 ${Fmt.loanCode(loan.id)}',
          icon: Icons.repeat,
        ),
        const SizedBox(height: 14),
        Text(
          'Secure the loan',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'A refundable deposit protects the owner, the insurance covers the '
          'loan, and the rent is the per-day rate times the days you keep it.',
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),

        // ---- item summary ----
        AppCard(
          child: Row(
            children: [
              NetImage(
                url: AppStatic.imageUrl(loan.itemImage),
                width: 72,
                height: 72,
                radius: 14,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.itemTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Fmt.range(loan.startDate, loan.endDate)} \u00b7 '
                      '${Fmt.daysText(Fmt.totalDays(loan.startDate, loan.endDate))}',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- breakdown ----
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How it is calculated',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              MoneyRow(
                label: 'Item value',
                subtitle: 'Set by ${loan.ownerName}',
                amount: charges.itemValue,
              ),
              MoneyRow(
                label: 'Deposit',
                subtitle: '20% of the item value \u00b7 refundable',
                amount: charges.depositAmount,
                amountColor: charges.depositPaid ? scheme.secondary : null,
              ),
              if (charges.hasRental)
                MoneyRow(
                  label: 'Rent',
                  subtitle: charges.rentalDays > 0
                      ? '${Fmt.money(charges.perDayCharge)}/day \u00d7 ${Fmt.daysText(charges.rentalDays)}'
                      : 'Set by ${loan.ownerName}',
                  amount: charges.rentalTotal,
                  amountColor: charges.rentalPaid ? scheme.secondary : null,
                ),
              MoneyRow(
                label: 'Insurance',
                subtitle: '5% of the item value per week \u00b7 $weeks week(s)',
                amount: charges.insuranceAmount,
                amountColor: charges.insurancePaid ? scheme.secondary : null,
              ),
              const Divider(height: 22),
              MoneyRow(
                label: 'Total',
                amount: charges.totalAmount,
                emphasize: true,
              ),
              const Divider(height: 22),
              MoneyRow(
                label: charges.amountDue > 0 ? 'Still to pay' : 'All settled',
                amount: charges.amountDue,
                amountColor: charges.amountDue > 0
                    ? scheme.error
                    : scheme.secondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- payment state ----
        AppCard(
          child: Column(
            children: [
              _statusRow(
                'Deposit',
                charges.depositPaid,
                charges.depositPaidAt,
                charges.depositMethod,
                charges.depositRefunded ? 'Refunded' : 'Paid',
              ),
              const SizedBox(height: 10),
              _statusRow(
                'Insurance',
                charges.insurancePaid,
                charges.insurancePaidAt,
                charges.insuranceMethod,
                'Paid',
              ),
              if (charges.hasRental) ...[
                const SizedBox(height: 10),
                _statusRow(
                  'Rent',
                  charges.rentalPaid,
                  null,
                  null,
                  'Paid',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (charges.amountDue <= 0)
          const InfoBanner(
            icon: Icons.verified_user_outlined,
            text:
                'Everything is settled. You can now scan or enter the owner\u2019s '
                'handover code to confirm pickup.',
          )
        else ...[
          Text(
            'Choose a payment method',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'The gateway is running in demo mode: nothing is charged, the app '
            'just records the method you picked.',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          PaymentMethodSelector(
            selected: _method,
            onChanged: (value) => setState(() => _method = value),
          ),
          const SizedBox(height: 8),
          if (!charges.canPayDeposit && !charges.insurancePaid)
            InfoBanner(
              icon: Icons.lock_outline,
              text: 'Pay the deposit first — the insurance and the rent sit on '
                  'top of it.',
              bg: scheme.tertiaryContainer,
              fg: scheme.onTertiaryContainer,
            ),
          if (charges.canPayDeposit || charges.canPayInsurance)
            InfoBanner(
              icon: Icons.info_outline,
              text: charges.canPayDeposit
                  ? 'The deposit of ${Fmt.money(charges.depositAmount)} comes '
                        'back to you after the return is confirmed.'
                  : 'The insurance of ${Fmt.money(charges.insuranceAmount)} is '
                        'consumed by the loan and is not refunded.',
            ),
          if (!charges.canPayDeposit && charges.canPayRental &&
              !charges.insurancePaid)
            InfoBanner(
              icon: Icons.payments_outlined,
              text: 'The rent of ${Fmt.money(charges.rentalTotal)} covers the '
                  '${Fmt.daysText(charges.rentalDays)} of this loan.',
            ),
        ],
      ],
    );
  }

  Widget _statusRow(
    String label,
    bool paid,
    DateTime? paidAt,
    String? method,
    String paidLabel,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = paid
        ? (scheme.secondaryContainer, scheme.secondary)
        : (scheme.tertiaryContainer, scheme.onTertiaryContainer);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(paid ? Icons.check_circle : Icons.schedule, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: fg,
                  ),
                ),
                Text(
                  paid
                      ? '$paidLabel'
                            '${method != null ? ' \u00b7 ${AppStatic.pretty(method)}' : ''}'
                            '${paidAt != null ? ' \u00b7 ${Fmt.ago(paidAt)}' : ''}'
                      : 'Not paid yet',
                  style: TextStyle(fontSize: 13, color: fg),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
