import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../utils/format.dart';
import '../../core/constants/app_static.dart';
import '../widgets/app_widgets.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/community_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../../data/models/loan_model.dart';
import './qr_scanner_screen.dart';
import './deposit_insurance_screen.dart';

/// Handover confirmation.
///
/// - OWNER sees the one-time 6-digit code (+ QR) and shows it to the borrower.
/// - BORROWER scans the QR or types that code and confirms the handover.
class HandoverScreen extends StatefulWidget {
  final int loanId;
  const HandoverScreen({super.key, required this.loanId});

  @override
  State<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends State<HandoverScreen> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  LoanModel? _loan;
  bool _loading = true;

  /// True only for a manual / automatic re-fetch: the content stays on screen
  /// (button spinner) instead of being replaced by the full-page spinner.
  bool _refreshing = false;
  String? _error;
  bool _checked = false;
  bool _startingChat = false;
  String? _handoverPhotoPath;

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
    _codeFocus.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  void _appendDigit(String digit) {
    if (_code.text.length >= 6) return;
    setState(() => _code.text = '${_code.text}$digit');
  }

  void _backspaceDigit() {
    if (_code.text.isEmpty) return;
    setState(
      () => _code.text = _code.text.substring(0, _code.text.length - 1),
    );
  }

  KeyEventResult _handleCodeKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final label = event.logicalKey.keyLabel;
    if (label.length == 1 && RegExp(r'^[0-9]$').hasMatch(label)) {
      _appendDigit(label);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _backspaceDigit();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter &&
        _checked &&
        _code.text.trim().length == 6) {
      _confirm();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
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

  /// Keeps the owner's poll running only while waiting for the borrower to
  /// confirm handover; the borrower's screen is driven by their own taps.
  void _syncPolling() {
    final loan = _loan;
    final me = context.read<AuthViewModel>().user?.id;
    final shouldPoll = loan != null && me == loan.ownerId && loan.awaitingHandover;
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
    if (_handoverPhotoPath != null) {
      try {
        await context.read<CommunityViewModel>().uploadHandoverPhoto(
          widget.loanId,
          _handoverPhotoPath!,
        );
      } catch (_) {}
      if (!mounted) return;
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
        loanViewModel.error ?? loanViewModel.actionError ?? 'Wrong code',
        isError: true,
      );
    }
  }

  /// Scans the owner's QR code and fills the 6-digit code into the input field.
  Future<void> _scanQR() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (!mounted || scanned == null) return;
    final code = scanned.replaceAll(RegExp(r'\s+'), '').trim();
    if (RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _code.text = code);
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
    final isOwner = loan != null && me == loan.ownerId;

    return Scaffold(
      // The header lives inside the scroll view as a pinned app bar, so it
      // stays on top (with a shadow once the page scrolls) while the content
      // moves underneath it. The action row stays outside the scroll.
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                _header(loan, isOwner),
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
                      child: _content(loan, isOwner, busy),
                    ),
                  ),
              ],
            ),
          ),
          // The bottom row only carries the "done" actions of a finished
          // handover. While waiting, the owner's refresh sits in the code
          // panel and the borrower's in the header, so there is a single
          // refresh control per role instead of three.
          if (ready && !loan!.awaitingHandover) _bottomBar(loan),
        ],
      ),
    );
  }

  /// Pinned top bar: back button + title, plus the refresh action both sides
  /// can use while the handover has not happened yet.
  Widget _header(LoanModel? loan, bool isOwner) {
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
            tooltip: 'Message',
            onPressed: _startingChat ? null : _openChat,
            icon: _startingChat
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : Icon(Icons.chat_bubble_outline, color: scheme.primary),
          ),
        // The owner's refresh lives in the code panel below, where the handover
        // code actually is; the header keeps it for the borrower, whose only
        // other view of the loan is this bar.
        if (awaiting && !isOwner)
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
  Widget _content(LoanModel loan, bool isOwner, bool busy) {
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
                    : 'Ready to receive it?'),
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
                    ? 'Meet ${loan.borrowerName}, check the item together, and show this code for them to confirm.'
                    : 'Meet ${loan.ownerName}, check the item together, then scan their QR or enter the code they show you.'),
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

        if (!started && isOwner) _ownerQrCode(loan),
        if (!started && !isOwner) _borrowerCodeEntry(busy),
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
  ///
  /// Only the finished handover has actions here: while the loan is still
  /// waiting, the owner's refresh lives in the code panel and the borrower's
  /// in the header, so this row stays out of the way.
  Widget _bottomBar(LoanModel loan) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Row(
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
                'Ask ${loan.borrowerName} to settle the deposit and insurance '
                'before you hand the item over.',
                style:  TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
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

  Widget _ownerQrCode(LoanModel loan) {
    final scheme = Theme.of(context).colorScheme;
    final code = loan.handoverCode ?? '';
    final settled = !loan.hasCharges || loan.chargesSettled;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: scheme.outline),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                'SCAN TO HANDOVER',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 18),
              if (code.length == 6)
                // The QR itself has to stay on white: a scanner needs a light
                // quiet zone, and that is a functional requirement, not a theme
                // choice.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outline.withValues(alpha: 0.5)),
                  ),
                  child: QrImageView(
                    data: code,
                    size: 184,
                    padding: EdgeInsets.zero,
                  ),
                )
              else
                Container(
                  width: 212,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 24,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.qr_code_2,
                        size: 48,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _refreshing
                            ? 'Generating handover QR...'
                            : 'Handover QR is not ready yet',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: _refreshing
                            ? null
                            : () => _load(refreshing: true),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Refresh QR & code'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                'OR ENTER CODE',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i == 3) const SizedBox(width: 10),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: 50,
                      width: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        i < code.length ? code[i] : '-',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: settled
                      ? scheme.secondaryContainer
                      : scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: settled
                            ? scheme.secondary
                            : scheme.onTertiaryContainer,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      settled
                          ? 'Waiting for ${loan.borrowerName}'
                          : 'Settle charges before pickup',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: settled
                            ? scheme.secondary
                            : scheme.onTertiaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Show this QR code or 6-digit code to ${loan.borrowerName} at pickup.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _borrowerCodeEntry(bool busy) {
    final scheme = Theme.of(context).colorScheme;
    final current = _code.text.trim();
    final activeIndex = current.length < 6 ? current.length : 5;
    final canConfirm = _checked && current.length == 6 && !busy;

    return Focus(
      focusNode: _codeFocus,
      onKeyEvent: _handleCodeKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'HANDOVER CODE',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => _codeFocus.requestFocus(),
            child: Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < current.length
                            ? scheme.primaryContainer.withValues(alpha: 0.3)
                            : scheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: i == activeIndex
                              ? scheme.primary
                              : scheme.outline,
                          width: i == activeIndex ? 2 : 1.2,
                        ),
                      ),
                      child: Text(
                        i < current.length ? current[i] : '',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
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
                      'I received the complete item and checked that everything is in working condition.',
                      style: TextStyle(fontSize: 14, height: 1.35),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 1200,
                      imageQuality: 80,
                    );
                    if (picked != null && mounted) {
                      setState(() => _handoverPhotoPath = picked.path);
                    }
                  },
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: Text(
              _handoverPhotoPath == null
                  ? 'Add handover condition photo (optional)'
                  : 'Handover photo attached',
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            text: 'Confirm handover',
            icon: Icons.check,
            isLoading: busy,
            onPressed: canConfirm ? _confirm : null,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _scanQR,
            icon: const Icon(Icons.qr_code_scanner, size: 20),
            label: const Text('Scan QR code'),
          ),
          const SizedBox(height: 14),
          _CodeKeypad(
            onDigit: _appendDigit,
            onBackspace: _backspaceDigit,
          ),
        ],
      ),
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

/// Clean 3x4 numeric keypad matching the 6-digit handover entry boxes.
class _CodeKeypad extends StatelessWidget {
  const _CodeKeypad({required this.onDigit, required this.onBackspace});

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'back'],
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: 8),
            Row(
              children: [
                for (var c = 0; c < rows[r].length; c++) ...[
                  if (c > 0) const SizedBox(width: 8),
                  Expanded(child: _key(context, rows[r][c], scheme)),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _key(BuildContext context, String value, ColorScheme scheme) {
    if (value.isEmpty) {
      return const SizedBox(height: 52);
    }
    final isBack = value == 'back';
    return Material(
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: isBack ? onBackspace : () => onDigit(value),
        child: Container(
          height: 52,
          alignment: Alignment.center,
          child: isBack
              ? Icon(
                  Icons.backspace_outlined,
                  size: 22,
                  color: scheme.onSurface,
                )
              : Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
        ),
      ),
    );
  }
}
