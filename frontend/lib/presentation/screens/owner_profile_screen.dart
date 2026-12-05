import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/community_models.dart';
import '../../data/models/item_model.dart';
import '../../data/models/review_model.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/community_viewmodel.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../viewmodels/item_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import '../viewmodels/review_viewmodel.dart';
import '../widgets/app_widgets.dart';
import '../widgets/trust_dispute_widgets.dart';
import './chat_page.dart';
import './item_details_screen.dart';
import './reviews_screen.dart';

/// Public profile view for an item owner, displaying their peer rating,
/// received reviews, and active campus listings.
class OwnerProfileScreen extends StatefulWidget {
  final int ownerId;
  final String ownerName;
  final String? ownerAvatar;
  final ItemModel? contextItem;

  const OwnerProfileScreen({
    super.key,
    required this.ownerId,
    required this.ownerName,
    this.ownerAvatar,
    this.contextItem,
  });

  @override
  State<OwnerProfileScreen> createState() => _OwnerProfileScreenState();
}

class _OwnerProfileScreenState extends State<OwnerProfileScreen> {
  ReviewSummary _summary = const ReviewSummary();
  List<ReviewModel> _reviews = const [];
  TrustProfile? _trust;
  bool _loading = true;
  bool _startingChat = false;
  int _tab = 0; // 0 = Reviews, 1 = Listings

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final reviewVm = context.read<ReviewViewModel>();
    final communityVm = context.read<CommunityViewModel?>();
    final res = await reviewVm.getUserReviews(
      widget.ownerId,
      limit: 20,
    );
    TrustProfile? trust;
    if (communityVm != null) {
      trust = await communityVm.fetchTrust(widget.ownerId);
    }
    if (!mounted) return;
    setState(() {
      _summary = res.summary;
      _reviews = res.reviews.data;
      _trust = trust;
      _loading = false;
    });
  }

  Future<void> _messageOwner(List<ItemModel> ownerItems) async {
    final anchor = widget.contextItem ?? ownerItems.firstOrNull;
    if (anchor == null || _startingChat) return;
    setState(() => _startingChat = true);
    try {
      final vm = context.read<ConversationViewModel>();
      final conv = await vm.startItemConversation(
        participantId: widget.ownerId,
        itemId: anchor.id,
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
          builder: (_) => ChatPage(
            conversation: conv,
            contextNote: 'Item: ${anchor.title}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _startingChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final me = context.watch<AuthViewModel>().user;
    final isMe = me?.id == widget.ownerId;
    final allItems = context.watch<ItemViewModel>().items;
    final loans = context.watch<LoanViewModel>();
    final requests = context.watch<RequestViewModel>();
    final canBorrowChat =
        me?.role == 'admin' ||
        loans.activeBorrowing.any((l) => l.ownerId == widget.ownerId) ||
        loans.activeLending.any((l) => l.borrowerId == widget.ownerId) ||
        requests.sent.any(
          (r) =>
              r.ownerId == widget.ownerId && (r.isPending || r.isApproved),
        ) ||
        requests.received.any(
          (r) =>
              r.requesterId == widget.ownerId && (r.isPending || r.isApproved),
        );
    final ownerItems = [
      if (widget.contextItem != null &&
          !allItems.any((i) => i.id == widget.contextItem!.id))
        widget.contextItem!,
      ...allItems.where((i) => i.ownerId == widget.ownerId),
    ];

    final ratingText = _summary.total == 0
        ? 'No reviews yet'
        : '${_summary.average.toStringAsFixed(1)} \u2605 (${_summary.total} review${_summary.total == 1 ? '' : 's'})';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Member profile'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    AppCard(
                      child: Column(
                        children: [
                          UserAvatar(
                            name: widget.ownerName,
                            avatar: widget.ownerAvatar,
                            radius: 40,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.ownerName,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              PillTag(
                                text: (_trust?.isStudentVerified ?? false)
                                    ? 'Student ID verified'
                                    : 'Verified student email',
                                icon: (_trust?.isStudentVerified ?? false)
                                    ? Icons.verified
                                    : Icons.verified_outlined,
                              ),
                              PillTag(
                                text: ratingText,
                                icon: Icons.star_rounded,
                                bg: scheme.secondaryContainer,
                                fg: scheme.onSecondaryContainer,
                              ),
                            ],
                          ),
                          if (!isMe &&
                              (widget.contextItem != null ||
                                  ownerItems.isNotEmpty)) ...[
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _startingChat
                                  ? null
                                  : () {
                                      if (!canBorrowChat) {
                                        showSnack(
                                          context,
                                          'User-to-user chat opens during an active borrow request or loan.',
                                        );
                                        return;
                                      }
                                      _messageOwner(ownerItems);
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
                                    ),
                              label: Text('Message ${widget.ownerName}'),
                            ),
                          ],
                          if (!isMe) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                TextButton.icon(
                                  onPressed: () => showReportUserSheet(
                                    context,
                                    widget.ownerId,
                                    widget.ownerName,
                                  ),
                                  icon: Icon(
                                    Icons.flag_outlined,
                                    size: 16,
                                    color: scheme.error,
                                  ),
                                  label: Text(
                                    'Report',
                                    style: TextStyle(color: scheme.error),
                                  ),
                                ),
                                Builder(
                                  builder: (ctx) {
                                    final community = ctx.watch<CommunityViewModel>();
                                    final isBlocked = community.blockedUserIds
                                        .contains(widget.ownerId);
                                    return TextButton.icon(
                                      onPressed: () async {
                                        final ok = await community.toggleBlock(
                                          widget.ownerId,
                                        );
                                        if (!ctx.mounted) return;
                                        if (ok) {
                                          ctx.read<ItemViewModel>().load();
                                          showSnack(
                                            ctx,
                                            isBlocked
                                                ? 'User unblocked.'
                                                : 'User blocked. Their listings are hidden.',
                                          );
                                        }
                                      },
                                      icon: Icon(
                                        isBlocked
                                            ? Icons.lock_open_outlined
                                            : Icons.block,
                                        size: 16,
                                      ),
                                      label: Text(
                                        isBlocked ? 'Unblock' : 'Block user',
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TrustScoreCard(trust: _trust, loading: _loading),
                    const SizedBox(height: 16),
                    SegmentedTabs(
                      labels: [
                        'Reviews (${_summary.total})',
                        'Listings (${ownerItems.length})',
                      ],
                      selected: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 16),
                    if (_tab == 0) ...[
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_reviews.isEmpty)
                        const EmptyState(
                          icon: Icons.rate_review_outlined,
                          title: 'No reviews yet',
                          message:
                              'This member has not received any reviews yet.',
                        )
                      else
                        for (final r in _reviews) ...[
                          ReviewTile(review: r),
                          const SizedBox(height: 12),
                        ],
                    ] else ...[
                      if (ownerItems.isEmpty)
                        const EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No public listings',
                          message: 'No active listings found for this member.',
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                mainAxisExtent: 278,
                              ),
                          itemCount: ownerItems.length,
                          itemBuilder: (_, i) => ItemCard(
                            item: ownerItems[i],
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ItemDetailsScreen(item: ownerItems[i]),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
