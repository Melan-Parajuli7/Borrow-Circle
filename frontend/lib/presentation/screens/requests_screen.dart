import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../utils/format.dart';
import '../../core/constants/app_static.dart';
import '../widgets/app_widgets.dart';
import '../../data/models/loan_charges_model.dart';
import '../../data/models/request_model.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import './chat_page.dart';
import './handover_screen.dart';

/// "My requests" screen: Sent | Received.
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  int _tab = 0;
  bool _userPickedTab = false;
  bool _autoSwitchedToReceived = false;

  @override
  Widget build(BuildContext context) {
    final requestViewModel = context.watch<RequestViewModel>();
    if (!_userPickedTab &&
        !_autoSwitchedToReceived &&
        requestViewModel.pendingReceived > 0) {
      _tab = 1;
      _autoSwitchedToReceived = true;
    }
    final activeTab = _tab;
    final list = activeTab == 0
        ? requestViewModel.sent
        : requestViewModel.received;

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'My requests', showBack: false),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: SegmentedTabs(
              labels: [
                'Sent \u00b7 ${requestViewModel.sent.length}',
                requestViewModel.pendingReceived > 0
                    ? 'Received \u00b7 ${requestViewModel.received.length} (${requestViewModel.pendingReceived})'
                    : 'Received \u00b7 ${requestViewModel.received.length}',
              ],
              selected: activeTab,
              onChanged: (i) => setState(() {
                _userPickedTab = true;
                _tab = i;
              }),
            ),
          ),
          Expanded(
            child: requestViewModel.isLoading && list.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : requestViewModel.error != null && list.isEmpty
                ? ErrorState(
                    message: requestViewModel.error!,
                    onRetry: requestViewModel.load,
                  )
                : RefreshIndicator(
                    onRefresh: requestViewModel.load,
                    child: list.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 60),
                              EmptyState(
                                icon: Icons.inbox_outlined,
                                title: activeTab == 0
                                    ? 'No requests sent'
                                    : 'Nobody asked yet',
                                message: activeTab == 0
                                    ? 'Find something you need on Home and tap Request to borrow.'
                                    : 'When someone asks for your items, it will show up here.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            itemCount: list.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, i) => _RequestCard(
                              request: list[i],
                              isReceived: activeTab == 1,
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final RequestModel request;
  final bool isReceived;
  const _RequestCard({required this.request, required this.isReceived});

  /// The full breakdown the lender previews before the loan starts.
  ///
  /// The total already includes the per-day rent, so the rent must always be
  /// one of the rows: otherwise the numbers on the sheet do not add up.
  List<Widget> _chargesBreakdown(LoanCharges charges) => [
    MoneyRow(
      label: 'Deposit',
      subtitle: 'Refundable when the item comes back',
      amount: charges.depositAmount,
    ),
    if (charges.hasRental)
      MoneyRow(
        label: 'Rent',
        subtitle: charges.rentalDays > 0
            ? '${Fmt.money(charges.perDayCharge)}/day \u00d7 '
                  '${Fmt.daysText(charges.rentalDays)} \u00b7 what you earn'
            : 'What you earn \u00b7 not refunded',
        amount: charges.rentalTotal,
      ),
    MoneyRow(
      label: 'Insurance',
      subtitle: 'Covers the loan \u00b7 not refunded',
      amount: charges.insuranceAmount,
    ),
  ];

  Future<void> _startLoan(BuildContext context) async {
    final loanViewModel = context.read<LoanViewModel>();

    // Show the full breakdown first, so the owner knows what the borrower
    // will have to pay (and what they earn in rent) before the loan starts.
    final charges = await loanViewModel.fetchRequestCharges(request.id);
    if (!context.mounted) return;
    if (charges == null) {
      showSnack(
        context,
        loanViewModel.actionError ?? 'Could not work out the charges',
        isError: true,
      );
      return;
    }

    final proceed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Deposit, rent & insurance',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${request.requesterName} will pay this before the handover. '
                'The deposit comes back once you confirm the return; the rent '
                'and insurance are consumed by the loan.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              ..._chargesBreakdown(charges),
              const Divider(height: 22),
              MoneyRow(
                label: 'Total',
                amount: charges.totalAmount,
                emphasize: true,
              ),
              if (!charges.hasCharges) ...[
                const SizedBox(height: 10),
                const InfoBanner(
                  icon: Icons.info_outline,
                  text:
                      'No charges: the item has no value set, so there is '
                      'nothing to protect either way.',
                ),
              ],
              const SizedBox(height: 18),
              PrimaryButton(
                text: 'Start the loan',
                icon: Icons.handshake_outlined,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Not now'),
              ),
            ],
          ),
        ),
      ),
    );
    if (proceed != true || !context.mounted) return;

    final requestViewModel = context.read<RequestViewModel>();
    final loan = await loanViewModel.createLoan(request.id);
    if (!context.mounted) return;
    if (loan != null) {
      unawaited(requestViewModel.load());
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => HandoverScreen(loanId: loan.id)),
      );
    } else {
      showSnack(
        context,
        loanViewModel.actionError ?? 'Could not start the loan',
        isError: true,
      );
      AppNav.tabIndex.value = 2;
    }
  }

  /// Also surface the charges straight after an approval, so the borrower sees
  /// what they will owe the moment the request is granted.
  Future<void> _approveAndShowCharges(BuildContext context) async {
    final requestViewModel = context.read<RequestViewModel>();
    final loanViewModel = context.read<LoanViewModel>();
    final ok = await requestViewModel.approve(request.id);
    if (!context.mounted) return;
    showSnack(
      context,
      ok
          ? 'Request approved'
          : (requestViewModel.error ?? 'Something went wrong'),
      isError: !ok,
    );
    if (!ok) return;

    final charges = await loanViewModel.fetchRequestCharges(request.id);
    if (!context.mounted || charges == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What this loan will cost',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${request.requesterName} sees the same numbers and pays them '
                'before the handover. The rent is your earnings for the loan.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              ..._chargesBreakdown(charges),
              const Divider(height: 22),
              MoneyRow(
                label: 'Total',
                amount: charges.totalAmount,
                emphasize: true,
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                text: 'Got it',
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChat(BuildContext context) async {
    final vm = context.read<ConversationViewModel>();
    final otherId = isReceived ? request.requesterId : request.ownerId;
    final conv = await vm.startItemConversation(
      participantId: otherId,
      itemId: request.itemId,
      requestId: request.id,
    );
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
        builder: (_) => ChatPage(
          conversation: conv,
          contextNote:
              'Request: ${request.itemTitle} (${Fmt.range(request.startDate, request.endDate)})',
        ),
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<bool> Function() action,
    String okMessage,
  ) async {
    final requestViewModel = context.read<RequestViewModel>();
    final ok = await action();
    if (!context.mounted) return;
    showSnack(
      context,
      ok ? okMessage : (requestViewModel.error ?? 'Something went wrong'),
      isError: !ok,
    );
  }

  void _showDetails(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                request.itemTitle,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              _detail('Requested by', request.requesterName, scheme),
              _detail('Owner', request.ownerName, scheme),
              _detail(
                'Dates',
                '${Fmt.day(request.startDate)} \u2013 ${Fmt.day(request.endDate)}',
                scheme,
              ),
              _detail(
                'Duration',
                Fmt.daysText(Fmt.totalDays(request.startDate, request.endDate)),
                scheme,
              ),
              _detail('Status', AppStatic.pretty(request.status), scheme),
              if ((request.message ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '\u201c${request.message}\u201d',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: scheme.onSurfaceVariant,
                    fontSize: 16,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value, ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: scheme.onSurfaceVariant)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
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
    final requestViewModel = context.watch<RequestViewModel>();
    final busy = requestViewModel.isBusy;
    final who = isReceived ? request.requesterName : request.ownerName;
    final days = Fmt.totalDays(request.startDate, request.endDate);
    final statusText = (isReceived && request.isPending)
        ? 'Needs approval'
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
                text: isReceived ? 'Received' : 'Sent',
                icon: isReceived
                    ? Icons.move_to_inbox_outlined
                    : Icons.send_outlined,
              ),
              StatusChip(status: request.status, textOverride: statusText),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              NetImage(
                url: AppStatic.imageUrl(request.itemImage),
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
                      request.itemTitle,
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
                            who,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Fmt.range(request.startDate, request.endDate)} \u00b7 ${Fmt.daysText(days)}',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (isReceived && (request.message ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '\u201c${request.message}\u201d',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
            ),
          ],

          const SizedBox(height: 12),

          if (isReceived && request.isPending)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _showDetails(context),
                    child: const Text('View'),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 56,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: busy
                        ? null
                        : () => _run(
                            context,
                            () => requestViewModel.reject(request.id),
                            'Request rejected',
                          ),
                    child: const Icon(Icons.close),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    text: 'Approve',
                    icon: Icons.check,
                    isLoading: busy,
                    onPressed: () => _approveAndShowCharges(context),
                  ),
                ),
              ],
            )
          else if (isReceived && request.isApproved)
            _ActionGrid(
              leftKey: const Key('request-message-button'),
              rightKey: const Key('request-handover-button'),
              left: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => _openChat(context),
                icon: const Icon(Icons.message_outlined, size: 18),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Message', maxLines: 1, softWrap: false),
                ),
              ),
              right: PrimaryButton(
                text: request.loanId != null
                    ? 'Open handover'
                    : 'Start handover',
                icon: request.loanId != null
                    ? Icons.qr_code_scanner
                    : Icons.handshake_outlined,
                onPressed: request.loanId != null
                    ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              HandoverScreen(loanId: request.loanId!),
                        ),
                      )
                    : () => _startLoan(context),
              ),
            )
          else if (!isReceived && request.isPending)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Waiting for ${request.ownerName}\u2019s approval \u00b7 Sent ${Fmt.ago(request.createdAt)}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openChat(context),
                  icon: const Icon(Icons.message_outlined, size: 18),
                  label: const Text('Message'),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => _run(
                          context,
                          () => requestViewModel.cancel(request.id),
                          'Request cancelled',
                        ),
                  child: const Text('Cancel'),
                ),
              ],
            )
          else if (!isReceived && request.isApproved)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Approved \u00b7 ${request.ownerName} will start the handover. Check the Loans tab.',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _openChat(context),
                  icon: const Icon(Icons.message_outlined, size: 18),
                  label: const Text('Message owner'),
                ),
              ],
            )
          else
            Text(
              request.status == 'rejected'
                  ? 'This request was rejected.'
                  : 'This request was cancelled.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

/// Two actions side by side, split down the middle.
///
/// The card holds several actions that come in pairs, and a `Row` with flex
/// values gives each pair a different width. Both slots are the same size
/// here, with one consistent gap, so a short label ("Message") and a long one
/// ("Open handover") line up as a two-column grid instead of two oddly sized
/// buttons.
class _ActionGrid extends StatelessWidget {
  const _ActionGrid({
    required this.left,
    required this.right,
    this.leftKey,
    this.rightKey,
  });

  /// Left-hand action (usually the quiet one).
  final Widget left;

  /// Right-hand action (usually the primary one).
  final Widget right;

  /// Optional test keys, one per slot.
  final Key? leftKey;
  final Key? rightKey;

  /// Space between the two slots, matching the card's inner rhythm.
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Expanded(child: KeyedSubtree(key: leftKey, child: left)),
          const SizedBox(width: _gap),
          Expanded(child: KeyedSubtree(key: rightKey, child: right)),
        ],
      ),
    );
  }
}
