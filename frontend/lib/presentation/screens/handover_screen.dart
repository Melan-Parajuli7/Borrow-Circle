import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../utils/format.dart';
import '../../core/constants/app_static.dart';
import '../widgets/app_widgets.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../../data/models/loan_model.dart';
import './qr_scanner_screen.dart';
import './deposit_insurance_screen.dart';

/// Handover confirmation.
///
/// - BORROWER sees the one-time 6-digit code (+ QR) and shows it to the owner.
/// - OWNER types that code and confirms the handover.
class HandoverScreen extends StatefulWidget {
  final int loanId;
  const HandoverScreen({super.key, required this.loanId});

  @override
  State<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends State<HandoverScreen> {
  final _code = TextEditingController();
  LoanModel? _loan;
  bool _loading = true;

  /// True only for a manual / automatic re-fetch: the content stays on screen
  /// (button spinner) instead of being replaced by the full-page spinner.
  bool _refreshing = false;
  String? _error;
  bool _checked = false;
  bool _startingChat = false;

  /// Polls the loan while the borrower waits, so the code panel, the QR and
  /// the charges follow owner-side changes (e.g. a payment) without a tap.
  Timer? _pollTimer;

  /// How often the borrower's waiting screen re-reads the loan.
  static const _pollInterval = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    // Deferred so the first fetch cannot notify the LoanViewModel (and the
    // provider scope above it) while this element is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _code.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  /// Fetches the loan. A [refreshing] load keeps the current content visible
  /// and only shows the inline spinners, so the page never blanks out while
  /// the borrower is watching it.
  Future<void> _load({bool refreshing = false}) async {
    setState(() {
      _error = null;
      if (refreshing) {
        _refreshing = true;
      } else {
        _loading = true;
      }
    });
    final loanViewModel = context.read<LoanViewModel>();
    final loan = await loanViewModel.fetchLoan(widget.loanId);
    if (!mounted) return;
    final failed = loan == null;
    final keepContent = refreshing && _loan != null;
    setState(() {
      if (loan != null) _loan = loan;
      _error = failed && !keepContent
          ? (loanViewModel.actionError ?? 'Could not load this loan')
          : null;
      _loading = false;
      _refreshing = false;
    });
    // A background refresh that failed should not wipe a page the user is
    // reading; a quiet snackbar is enough.
    if (failed && keepContent) {
      showSnack(
        context,
        loanViewModel.actionError ?? 'Could not refresh the loan',
        isError: true,
      );
    }
    _syncPolling();
  }

  /// Keeps the borrower's poll running only while the item has not changed
  /// hands yet; the owner's screen is driven by their own taps.
  void _syncPolling() {
    final loan = _loan;
    final me = context.read<AuthViewModel>().user?.id;
    final shouldPoll = loan != null && me != loan.ownerId && loan.awaitingHandover;
    if (shouldPoll) {
      _pollTimer ??= Timer.periodic(_pollInterval, (_) => _load(refreshing: true));
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      showSnack(context, 'Enter the 6-digit code', isError: true);
      return;
    }
    final loanViewModel = context.read<LoanViewModel>();
    final ok = await loanViewModel.handover(widget.loanId, code);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      AppNav.tabIndex.value = 2;
      showSnack(context, 'Handover confirmed. The loan has started.');
    } else {
      showSnack(
        context,
        loanViewModel.actionError ?? 'Wrong code',
        isError: true,
      );
    }
  }

  /// Scans the borrower's QR code and fills the 6-digit code into the input field.
  Future<void> _scanQR() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (!mounted || scanned == null) return;
    final code = scanned.trim();
    if (code.length == 6) {
      _code.text = code;
    } else {
      showSnack(context, 'Invalid QR code', isError: true);
    }
  }

  /// Opens the deposit / insurance screen so the borrower can settle what is
  /// still outstanding before the handover.
  Future<void> _openPayments(LoanModel loan) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DepositInsuranceScreen(loan: loan)),
    );
    // Re-read the loan so the warnings disappear as soon as a payment goes
    // through; a background refresh keeps the page from flashing.
    await _load(refreshing: true);
  }

  Future<void> _openChat() async {
    setState(() => _startingChat = true);
    try {
      final vm = context.read<ConversationViewModel>();
      final conversation = await vm.startLoanConversation(widget.loanId);
      if (!mounted) return;
      if (conversation != null) {
        Navigator.pushNamed(
          context,
          '/chat',
          arguments: conversation,
        );
      } else if (vm.error != null) {
        showSnack(context, vm.error!, isError: true);
      }
    } finally {
      if (mounted) setState(() => _startingChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final loanViewModel = context.watch<LoanViewModel>();
    final me = authViewModel.user?.id;
    final busy = loanViewModel.isBusy;
    final loan = _loan;
    final ready = !_loading && _error == null && loan != null;

    return Scaffold(
      // The header lives inside the scroll view as a pinned app bar, so it
      // stays on top (with a shadow once the page scrolls) while the content
      // moves underneath it. The action row stays outside the scroll.
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                _header(loan),
                if (_loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null || loan == null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorState(
                      message: _error ?? 'Not found',
                      onRetry: () => _load(),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: _content(loan, me == loan.ownerId),
                    ),
                  ),
              ],
            ),
          ),
          if (ready) _bottomBar(loan, me == loan.ownerId, busy),
        ],
      ),
    );
  }

  /// Pinned top bar: back button + title, plus the refresh action both sides
  /// can use while the handover has not happened yet.
  Widget _header(LoanModel? loan) {
    final scheme = Theme.of(context).colorScheme;
    final awaiting = loan != null && loan.awaitingHandover;
    return SliverAppBar(
      pinned: true,
      backgroundColor: scheme.surface,
      // Only a shadow marks the scroll, the bar colour itself never shifts.
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 2,
      toolbarHeight: 68,
      // 48 button + the 14px gap the ScreenHeader design uses. Centered so
      // the app bar's tight leading constraints cannot stretch the 48x48
      // button to fill the whole leading area.
      leadingWidth: 62,
      leading: const Center(child: AppBackButton()),
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 0,
      title: Text(
        'Confirm handover',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      actions: [
        if (awaiting)
          IconButton(
            tooltip: 'Refresh status',
            onPressed: _refreshing ? null : () => _load(refreshing: true),
            icon: _refreshing
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : Icon(Icons.refresh, color: scheme.primary),
          ),
      ],
    );
  }

  /// Everything that scrolls: the loan summary, the charges, the code panel
  /// and the people / dates card.
  Widget _content(LoanModel loan, bool isOwner) {
    final scheme = Theme.of(context).colorScheme;
    final started = !loan.awaitingHandover;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PillTag(text: 'Loan \u00b7 ${Fmt.loanCode(loan.id)}', icon: Icons.repeat),
        const SizedBox(height: 14),
        Text(
          started
              ? 'Handover done'
              : (isOwner
                    ? 'Ready to hand it over?'
                    : 'Ready for your next project?'),
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          started
              ? 'This loan has already started.'
              : (isOwner
                    ? 'Meet ${loan.borrowerName}, check the item together, then enter the code they show you.'
                    : 'Meet ${loan.ownerName} and check the item together before confirming.'),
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
                      '${Fmt.range(loan.startDate, loan.endDate)} \u00b7 ${Fmt.daysText(Fmt.totalDays(loan.startDate, loan.endDate))}',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (!started) _chargesCard(loan, !isOwner),
        if (!started) const SizedBox(height: 16),

        if (!started && !isOwner) _borrowerCode(loan),
        if (!started && isOwner) _ownerCodeEntry(),
        if (started)
          const InfoBanner(
            icon: Icons.check_circle_outline,
            text: 'Handover confirmed. The item is on loan.',
          ),

        const SizedBox(height: 16),
        AppCard(
          child: Column(
            children: [
              _row('Borrower', loan.borrowerName),
              _row('Owner', loan.ownerName),
              _row('Pickup', Fmt.day(loan.startDate)),
              _row('Return by', Fmt.day(loan.endDate)),
            ],
          ),
        ),
      ],
    );
  }

  /// The pinned action row under the scrolling area.
  Widget _bottomBar(LoanModel loan, bool isOwner, bool busy) {
    final scheme = Theme.of(context).colorScheme;
    final started = !loan.awaitingHandover;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: started
            ? Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _startingChat ? null : _openChat,
                      child: _startingChat
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Message'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      text: 'Done',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              )
            : isOwner
            ? PrimaryButton(
                text: 'Confirm handover',
                icon: Icons.check,
                isLoading: busy,
                onPressed:
                    (_checked && loan.chargesSettled) ? _confirm : null,
              )
            // The borrower's call to action is a re-read of the loan: it is
            // filled with the brand teal and spins while it fetches.
            : FilledButton.icon(
                onPressed: _refreshing ? null : () => _load(refreshing: true),
                icon: _refreshing
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onPrimaryContainer,
                        ),
                      )
                    : const Icon(Icons.refresh),
                label: const Text('Refresh status'),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  disabledBackgroundColor: scheme.primaryContainer,
                  disabledForegroundColor: scheme.onPrimaryContainer,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
      ),
    );
  }

  /// Deposit + insurance state, and the nudge to pay whatever is missing.
  ///
  /// Both roles see this card: the borrower so they know what they still owe,
  /// the owner so they know the loan is secured before handing the item over.
  Widget _chargesCard(LoanModel loan, bool iAmBorrower) {
    final scheme = Theme.of(context).colorScheme;
    if (!loan.hasCharges) {
      return const InfoBanner(
        icon: Icons.verified_user_outlined,
        text: 'No charges for this item — the lister set no deposit, '
            'rent or insurance for it.',
      );
    }

    final settled = loan.chargesSettled;
    final (bg, fg) = settled
        ? (scheme.secondaryContainer, scheme.secondary)
        : (scheme.tertiaryContainer, scheme.onTertiaryContainer);
    final parts = <String>[
      if (loan.depositAmount > 0) 'deposit ${Fmt.money(loan.depositAmount)}',
      if (loan.rentalTotal > 0) 'rent ${Fmt.money(loan.rentalTotal)}',
      if (loan.insuranceAmount > 0) 'insurance ${Fmt.money(loan.insuranceAmount)}',
    ].join(' + ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                settled ? Icons.verified_user_outlined : Icons.shield_outlined,
                color: fg,
                size: 20,
              ),
              const SizedBox(width: 8),
               Expanded(
                child: Text(
                  'Charges \u00b7 $parts',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _chargeLine(
            'Deposit',
            loan.depositAmount,
            loan.depositPaid,
            loan.depositRefunded ? 'Refunded' : null,
          ),
          const SizedBox(height: 6),
          _chargeLine(
            'Rent',
            loan.rentalTotal,
            loan.rentalPaid,
            loan.rentalTotal > 0
                ? '${Fmt.money(loan.perDayCharge)}/day x ${Fmt.daysText(loan.rentalDays)}'
                : null,
          ),
          const SizedBox(height: 6),
          _chargeLine('Insurance', loan.insuranceAmount, loan.insurancePaid, null),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    settled
                        ? 'Everything is paid. The loan is secured.'
                        : 'Still to pay: ${Fmt.money(loan.amountDue)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
                if (!settled && iAmBorrower)
                  TextButton(
                    onPressed: () => _openPayments(loan),
                    child: const Text('Pay now'),
                  ),
              ],
            ),
          ),
          if (!settled && !iAmBorrower)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Ask ${loan.borrowerName} to pay all outstanding charges '
                '(deposit, rent, and insurance) before you can confirm handover.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: scheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chargeLine(
    String label,
    double amount,
    bool paid, [
    String? badge,
  ]) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(
          paid ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 18,
          color: paid ? scheme.secondary : scheme.onTertiaryContainer,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style:  TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ),
        if (badge != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              badge,
              style:  TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        Text(
          Fmt.money(amount),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: paid ? scheme.secondary : scheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _borrowerCode(LoanModel loan) {
    final scheme = Theme.of(context).colorScheme;
    final code = loan.handoverCode ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: [
          Text(
            'YOUR ONE-TIME HANDOVER CODE',
            style: TextStyle(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 56,
                  width: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // raised above the tinted panel, like the segmented tabs
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    i < code.length ? code[i] : '-',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (code.length == 6)
            // The QR itself has to stay on white: a scanner needs a light
            // quiet zone, and that is a functional requirement, not a theme
            // choice. Only its rounded frame follows the scheme.
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: code,
                size: 140,
                padding: EdgeInsets.zero,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            'Show this code to ${loan.ownerName}.',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }

  Widget _ownerCodeEntry() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
         Text(
          "Enter the borrower's 6-digit code",
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 30,
            letterSpacing: 10,
            fontWeight: FontWeight.w800,
          ),
          decoration: InputDecoration(
            hintText: '------',
            counterText: '',
            suffixIcon: IconButton(
              icon:  Icon(Icons.qr_code_scanner, color: scheme.primary),
              onPressed: _scanQR,
              tooltip: 'Scan QR code',
            ),
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: () => setState(() => _checked = !_checked),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: _checked,
                activeColor: scheme.primary,
                onChanged: (v) => setState(() => _checked = v ?? false),
              ),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'I handed over the complete item and checked that everything is in working condition.',
                    style: TextStyle(fontSize: 15, height: 1.35),
                  ),
                ),
              ),
            ],
          ),
        ),
         Text(
          'Only confirm after you gave the item. This starts the loan and records a safe handover.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _row(String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 16),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
