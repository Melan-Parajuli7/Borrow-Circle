import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../utils/format.dart';
import '../widgets/app_widgets.dart';
import '../../data/models/item_model.dart';
import '../../data/models/review_model.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../viewmodels/favorites_viewmodel.dart';
import '../viewmodels/item_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import '../viewmodels/review_viewmodel.dart';
import '../viewmodels/group_viewmodel.dart';
import './add_item_screen.dart';
import './chat_page.dart';
import './make_request_screen.dart';
import './owner_profile_screen.dart';

/// Item details screen.
class ItemDetailsScreen extends StatefulWidget {
  /// The item to display.
  final ItemModel item;
  const ItemDetailsScreen({super.key, required this.item});

  @override
  State<ItemDetailsScreen> createState() => _ItemDetailsScreenState();
}

class _ItemDetailsScreenState extends State<ItemDetailsScreen> {
  late ItemModel _item = widget.item;
  ReviewSummary? _ownerRating;
  List<ItemModel> _groupAlternatives = [];
  bool _loanLoading = false;
  bool _extrasLoaded = false;
  bool _startingChat = false;

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  // Fresh item data + owner rating + group alternatives.
  Future<void> _loadExtras() async {
    try {
      final itemViewModel = context.read<ItemViewModel>();
      final fresh = await itemViewModel.getItem(_item.id);
      if (mounted && fresh != null) setState(() => _item = fresh);
    } catch (_) {}
    if (mounted) setState(() => _extrasLoaded = true);

    try {
      final reviewViewModel = context.read<ReviewViewModel>();
      final result = await reviewViewModel.getUserReviews(
        _item.ownerId,
        limit: 1,
      );
      if (mounted) setState(() => _ownerRating = result.summary);
    } catch (_) {}

    if (!_item.isGroupItem) {
      try {
        final groupViewModel = context.read<GroupViewModel>();
        final alts = await groupViewModel.findGroupAlternatives(_item.title);
        if (mounted)
          setState(
            () =>
                _groupAlternatives = alts.where((i) => i.isAvailable).toList(),
          );
      } catch (_) {
        // Optional info, ignore errors
      }
    }
  }

  /// Shows the dates of the loan that currently holds this item.
  ///
  /// The feed item may have been loaded before the handover, so when the
  /// dates are missing we re-read the single item (which carries the active
  /// loan) before opening the dialog.
  Future<void> _showLoanDetails() async {
    if (_loanLoading) return;

    var item = _item;
    if (item.activeLoan == null) {
      setState(() => _loanLoading = true);
      final fresh = await context.read<ItemViewModel>().getItem(item.id);
      if (!mounted) return;
      setState(() {
        _loanLoading = false;
        if (fresh != null) _item = fresh;
      });
      item = fresh ?? _item;
    }
    if (!mounted) return;

    final loan = item.activeLoan;
    if (loan == null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text('No active loan'),
          content: const Text(
            'This listing is marked unavailable, but no loan is holding it '
            'right now. If the item is back, turn availability on again from '
            'My listings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final scheme = Theme.of(context).colorScheme;
    final days = Fmt.totalDays(loan.startDate, loan.endDate);
    final overdue = loan.stage == 'overdue' || Fmt.daysLeft(loan.endDate) < 0;
    final borrower = loan.borrowerName.trim();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(
              overdue
                  ? Icons.warning_amber_rounded
                  : Icons.event_available_outlined,
              color: overdue ? scheme.error : scheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(overdue ? 'Loan overdue' : 'Currently on loan'),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                overdue
                    ? 'This item was due back on ${Fmt.day(loan.endDate)}.'
                    : 'The item is due back on '
                          '${Fmt.dayWithWeekday(loan.endDate)}.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (borrower.isNotEmpty)
                _InfoRow(label: 'Borrowed by', value: borrower),
              _InfoRow(label: 'Start date', value: Fmt.day(loan.startDate)),
              _InfoRow(label: 'End date', value: Fmt.day(loan.endDate)),
              if (days > 0)
                _InfoRow(label: 'Duration', value: Fmt.daysText(days)),
              const SizedBox(height: 12),
              InfoBanner(
                icon: overdue ? Icons.schedule : Icons.check_circle_outline,
                text: overdue
                    ? 'The owner can confirm the return from the Loans tab '
                          'once the item is back.'
                    : 'The item becomes available again after the owner '
                          'confirms the return.',
                bg: overdue ? scheme.errorContainer : scheme.primaryContainer,
                fg: overdue ? scheme.onErrorContainer : scheme.primary,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _messageOwner() async {
    if (_startingChat) return;
    setState(() => _startingChat = true);
    try {
      final vm = context.read<ConversationViewModel>();
      final conv = await vm.startItemConversation(
        participantId: _item.ownerId,
        itemId: _item.id,
      );
      if (!mounted) return;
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
          builder: (_) =>
              ChatPage(conversation: conv, contextNote: 'Item: ${_item.title}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _startingChat = false);
    }
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('Delete item?'),
          content: const Text('This cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Delete', style: TextStyle(color: scheme.error)),
            ),
          ],
        );
      },
    );
    if (sure != true || !mounted) return;

    final itemViewModel = context.read<ItemViewModel>();
    final ok = await itemViewModel.deleteItem(_item.id);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      showSnack(context, 'Item deleted');
    } else {
      showSnack(
        context,
        itemViewModel.error ?? 'Could not delete the item',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final authViewModel = context.watch<AuthViewModel>();
    final me = authViewModel.user;
    final isMine = me?.id == _item.ownerId;
    final item = _item;
    // Until the single-item call returns we cannot tell an actual loan from a
    // listing the owner simply switched off, so treat "not available" as a
    // loan while the details are still loading.
    final onLoan =
        item.activeLoan != null ||
        item.isOnLoan ||
        (!item.isAvailable && !_extrasLoaded);
    final unavailable = !item.isAvailable && !onLoan;

    String ratingText = 'Verified student';
    if (_ownerRating != null && _ownerRating!.total > 0) {
      ratingText =
          'Verified student \u00b7 ${_ownerRating!.average.toStringAsFixed(1)} \u2605 (${_ownerRating!.total} reviews)';
    }

    final favorites = context.watch<FavoritesViewModel>();
    final requests = context.watch<RequestViewModel>();
    final loans = context.watch<LoanViewModel>();
    final isFav = favorites.isFavorite(item.id);
    final canBorrowChat =
        me?.role == 'admin' ||
        loans.activeBorrowing.any((l) => l.itemId == item.id) ||
        loans.activeLending.any((l) => l.itemId == item.id) ||
        requests.sent.any(
          (r) => r.itemId == item.id && (r.isPending || r.isApproved),
        ) ||
        requests.received.any(
          (r) => r.itemId == item.id && (r.isPending || r.isApproved),
        );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Item details',
              trailing: SquareIconButton(
                icon: isFav ? Icons.favorite : Icons.favorite_border,
                onTap: () async {
                  final saved = await favorites.toggle(item.id);
                  if (!context.mounted) return;
                  showSnack(
                    context,
                    saved ? 'Saved to favorites' : 'Removed from saved items',
                  );
                },
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NetImage(
                      url: AppStatic.imageUrl(item.imageUrl),
                      width: double.infinity,
                      height: 230,
                      radius: 22,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PillTag(
                          text: item.isGroupItem ? 'Group item' : 'Peer item',
                          icon: item.isGroupItem
                              ? Icons.groups_outlined
                              : Icons.person_outline,
                        ),
                        PillTag(
                          text: onLoan
                              ? 'On loan'
                              : (unavailable ? 'Unavailable' : 'Available'),
                          bg: item.isAvailable
                              ? scheme.primaryContainer
                              : scheme.tertiaryContainer,
                          fg: item.isAvailable
                              ? scheme.primary
                              : scheme.onTertiaryContainer,
                        ),
                        if (item.isExamEssential)
                          const PillTag(
                            text: 'Exam essential',
                            icon: Icons.school_outlined,
                          ),
                        if (item.minBorrowerRating > 0)
                          PillTag(
                            text:
                                'Min ${item.minBorrowerRating.toStringAsFixed(1)} \u2605',
                            icon: Icons.shield_outlined,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        item.category ?? 'Other',
                        if (item.pickupZone != null && item.pickupZone!.isNotEmpty)
                          'Pickup: ${item.pickupZone}',
                        if (item.borrowCount > 0)
                          'Borrowed ${item.borrowCount}x',
                      ].join(' \u00b7 '),
                      style: TextStyle(
                        fontSize: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ItemPricingCard(item: item),
                    const SizedBox(height: 18),

                    // Owner card
                    AppCard(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OwnerProfileScreen(
                            ownerId: item.ownerId,
                            ownerName: item.ownerName,
                            ownerAvatar: item.ownerAvatar,
                            contextItem: item,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          UserAvatar(
                            name: item.ownerName,
                            avatar: item.ownerAvatar,
                            radius: 28,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.ownerName,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ratingText,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    Text(
                      'About this item',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (item.description == null ||
                              item.description!.trim().isEmpty)
                          ? 'No description provided.'
                          : item.description!,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.45,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _InfoRow(
                      label: 'Condition',
                      value: AppStatic.pretty(item.condition),
                    ),
                    if (item.isGroupItem && item.groupName != null)
                      _InfoRow(label: 'Group', value: item.groupName!),
                    const _InfoRow(
                      label: 'Borrowing limit',
                      value: 'Up to ${AppStatic.maxBorrowDays} days',
                    ),
                    const SizedBox(height: 14),

                    if (!item.isAvailable && isMine) ...[
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _showLoanDetails,
                        child: InfoBanner(
                          icon: Icons.event_busy_outlined,
                          text: item.activeLoan != null
                              ? 'On loan ${Fmt.range(item.activeLoan!.startDate, item.activeLoan!.endDate)}. Tap to see the full loan details.'
                              : item.isOnLoan
                              ? 'This item is on loan. Tap to see the loan dates.'
                              : 'This listing is marked unavailable. Tap for details, or switch availability back on in My listings.',
                          bg: scheme.tertiaryContainer,
                          fg: scheme.onTertiaryContainer,
                        ),
                      ),
                    ],

                    if (_groupAlternatives.isNotEmpty && !isMine) ...[
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MakeRequestScreen(
                              item: item,
                              groupAlternatives: _groupAlternatives,
                              startAsGroup: true,
                            ),
                          ),
                        ),
                        child: InfoBanner(
                          icon: Icons.groups_outlined,
                          text:
                              'Need a group-owned kit instead?\n${_groupAlternatives.first.groupName ?? 'A group'} has ${_groupAlternatives.length} available. Tap here or choose Peer-to-Group when making your request.',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Bottom button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: isMine
                  ? Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AddItemScreen(editItem: item),
                                ),
                              );
                              _loadExtras();
                            },
                            child: const Text('Edit'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.error,
                            ),
                            onPressed: _delete,
                            child: const Text('Delete'),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _startingChat
                                ? null
                                : () {
                                    if (!canBorrowChat) {
                                      showSnack(
                                        context,
                                        'User-to-user chat is only available during an active borrow request or loan.',
                                      );
                                      return;
                                    }
                                    _messageOwner();
                                  },
                            icon: _startingChat
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    canBorrowChat
                                        ? Icons.message_outlined
                                        : Icons.lock_outline,
                                    size: 18,
                                  ),
                            label: const Text('Message'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(
                            text: item.isAvailable
                                ? 'Request to borrow'
                                : (onLoan ? 'Currently on loan' : 'Unavailable'),
                            icon: item.isAvailable
                                ? Icons.arrow_forward
                                : (onLoan
                                      ? Icons.event_outlined
                                      : Icons.block_outlined),
                            isLoading: _loanLoading,
                            onPressed: item.isAvailable
                                ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => MakeRequestScreen(
                                        item: item,
                                        groupAlternatives: _groupAlternatives,
                                      ),
                                    ),
                                  )
                                : _showLoanDetails,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 16),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w600,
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
