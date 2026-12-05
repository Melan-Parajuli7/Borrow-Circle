import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/review_model.dart';
import '../utils/format.dart';
import '../viewmodels/review_viewmodel.dart';
import '../widgets/app_widgets.dart';

/// Displays reviews received and given by the signed-in user.
class ReviewsScreen extends StatefulWidget {
  /// Initial tab index: `0` for Received, `1` for Given.
  final int initialTab;

  const ReviewsScreen({super.key, this.initialTab = 0});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ReviewViewModel>().loadAllReviews();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vm = context.watch<ReviewViewModel>();
    final items = _tab == 0 ? vm.received : vm.given;
    final summary = vm.summary;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'My reviews'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                children: [
                  if (_tab == 0)
                    AppCard(
                      color: scheme.primaryContainer,
                      borderColor: scheme.primaryContainer,
                      child: Row(
                        children: [
                          Container(
                            height: 52,
                            width: 52,
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Icons.star_rounded,
                              color: scheme.primary,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  summary.total == 0
                                      ? 'No ratings yet'
                                      : '${summary.average.toStringAsFixed(1)} out of 5.0',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  summary.total == 0
                                      ? 'Reviews from completed loans will appear here.'
                                      : 'Based on ${summary.total} peer review${summary.total == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_tab == 0) const SizedBox(height: 12),
                  SegmentedTabs(
                    labels: [
                      'Received (${vm.received.length})',
                      'Given (${vm.given.length})',
                    ],
                    selected: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ],
              ),
            ),
            Expanded(
              child: vm.isLoading && items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : vm.error != null && items.isEmpty
                  ? ErrorState(message: vm.error!, onRetry: vm.loadAllReviews)
                  : items.isEmpty
                  ? EmptyState(
                      icon: Icons.rate_review_outlined,
                      title: _tab == 0
                          ? 'No reviews received yet'
                          : 'No reviews written yet',
                      message: _tab == 0
                          ? 'Complete a loan on BorrowCircle to earn your first peer review.'
                          : 'After returning an item, you can rate and review the experience.',
                    )
                  : RefreshIndicator(
                      onRefresh: vm.loadAllReviews,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => ReviewTile(
                          review: items[i],
                          showReviewee: _tab == 1,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable card displaying a single peer review.
class ReviewTile extends StatelessWidget {
  final ReviewModel review;

  /// When `true`, highlights who received the review (`"To <name>"`).
  final bool showReviewee;

  const ReviewTile({
    super.key,
    required this.review,
    this.showReviewee = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final personName = showReviewee
        ? (review.revieweeName.isNotEmpty
              ? review.revieweeName
              : 'Campus member')
        : (review.reviewerName.isNotEmpty
              ? review.reviewerName
              : 'Campus member');
    final avatar = showReviewee ? null : review.reviewerAvatar;
    final comment = (review.comment ?? '').trim();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UserAvatar(name: personName, avatar: avatar, radius: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showReviewee ? 'For $personName' : personName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (review.itemTitle.isNotEmpty) review.itemTitle,
                        if (review.createdAt != null) Fmt.ago(review.createdAt),
                      ].join(' \u00b7 '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PillTag(
                text: '${review.rating}.0',
                icon: Icons.star_rounded,
                bg: scheme.primaryContainer,
                fg: scheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          StarRating(rating: review.rating, size: 18),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comment,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: scheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
