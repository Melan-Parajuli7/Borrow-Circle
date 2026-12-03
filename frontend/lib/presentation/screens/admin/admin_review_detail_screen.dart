import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_reviews_viewmodel.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one review: fields plus delete for moderation. Mirrors the
/// React `/reviews/:id` page.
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
    context.read<AdminReviewsViewModel>().loadReview(widget.id);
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

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Review', showBack: true),
          Expanded(
            child: review == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Review ${review.id}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${review.itemTitle}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Item',
                              value: Text(
                                review.itemTitle,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Reviewer',
                              value: Text(
                                review.reviewerName ?? 'User ${review.reviewerId}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Reviewee',
                              value: Text(
                                review.revieweeName ?? 'User ${review.revieweeId}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Rating',
                              value: Text(
                                '${review.rating} ${_stars(review.rating)}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Comment',
                              value: Text(
                                review.comment ?? '—',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Created',
                              value: Text(
                                Fmt.day(review.createdAt?.toIso8601String() ?? ''),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: FilledButton(
                            onPressed: vm.isLoading ? null : _delete,
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.error,
                            ),
                            child: const Text('Delete review'),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  String _stars(int rating) {
    var out = '';
    for (var i = 0; i < rating.clamp(0, 5); i++) out += '★';
    return out;
  }
}
