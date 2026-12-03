import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_reviews_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one review: fields plus delete for moderation.
class AdminReviewDetailScreen extends StatelessWidget {
  const AdminReviewDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as int;
    return AdminLayout(
      currentRoute: AdminRoutes.reviews,
      body: AdminGate(child: _ReviewDetailBody(id: id)),
    );
  }
}

class _ReviewDetailBody extends StatefulWidget {
  final int id;
  const _ReviewDetailBody({required this.id});

  @override
  State<_ReviewDetailBody> createState() => _ReviewDetailBodyState();
}

class _ReviewDetailBodyState extends State<_ReviewDetailBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminReviewsViewModel>().loadReview(widget.id);
    });
  }

  Future<void> _delete() async {
    final review = context.read<AdminReviewsViewModel>().selectedReview;
    if (review == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete review?'),
        content: Text(
          'Deleting the review for "${review.itemTitle}" removes it from the '
          'platform. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final success =
        await context.read<AdminReviewsViewModel>().removeReview(review.id);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AdminRoutes.reviews,
        (route) => false,
      );
    } else {
      showSnack(
        context,
        context.read<AdminReviewsViewModel>().error ?? 'Failed to delete review',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminReviewsViewModel>();
    final review = vm.selectedReview;
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return SafeArea(
      child: Column(
        children: [
          AdminPageHeader(
            title: review == null ? 'Review' : 'Review #${review.id}',
            subtitle: review == null ? 'Loading review…' : review.itemTitle,
            showBack: true,
            badge: review == null
                ? null
                : AdminBadge(
                    status: review.rating <= 2 ? 'poor' : 'fair',
                    icon: Icons.star_rounded,
                    textOverride: '${review.rating} / 5',
                    bgOverride: review.rating <= 2
                        ? scheme.errorContainer
                        : scheme.tertiaryContainer,
                    fgOverride: review.rating <= 2
                        ? scheme.error
                        : scheme.onTertiaryContainer,
                  ),
            trailing: AdminRefreshButton(
              loading: vm.isLoading,
              onPressed: () => vm.loadReview(widget.id),
            ),
          ),
          Expanded(
            child: review == null
                ? (vm.error != null
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: () => vm.loadReview(widget.id),
                      )
                    : const Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 20, pad, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AdminDetailCard(
                              title: 'Review details',
                              icon: Icons.rate_review_outlined,
                              rows: [
                                AdminDetailRow(
                                  label: 'Item',
                                  value: Text(review.itemTitle),
                                ),
                                AdminDetailRow(
                                  label: 'Reviewer',
                                  value: Text(
                                    review.reviewerName ??
                                        'User #${review.reviewerId}',
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Reviewee',
                                  value: Text(
                                    review.revieweeName ??
                                        'User #${review.revieweeId}',
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Rating',
                                  value: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      StarRating(
                                        rating: review.rating,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '(${review.rating}/5)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Comment',
                                  value: Text(
                                    (review.comment == null ||
                                            review.comment!.trim().isEmpty)
                                        ? '—'
                                        : review.comment!,
                                  ),
                                ),
                                AdminDetailRow(
                                  label: 'Created',
                                  value: Text(
                                    Fmt.day(
                                      review.createdAt?.toIso8601String() ?? '',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: scheme.errorContainer.withValues(
                                  alpha: 0.35,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: scheme.error.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Remove review',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: scheme.error,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Permanently removes this review from the platform.',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  FilledButton.icon(
                                    onPressed: vm.isLoading ? null : _delete,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: scheme.error,
                                      foregroundColor: scheme.onError,
                                      minimumSize: const Size(0, 44),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Delete review'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
