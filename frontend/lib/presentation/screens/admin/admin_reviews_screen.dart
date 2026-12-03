import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../data/models/admin_review.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_reviews_viewmodel.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Admin reviews screen: every review with rating/search filters, plus delete
/// for moderation. Mirrors the React `/reviews` page.
class AdminReviewsScreen extends StatefulWidget {
  const AdminReviewsScreen({super.key});

  @override
  State<AdminReviewsScreen> createState() => _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends State<AdminReviewsScreen> {
  final _search = TextEditingController();
  int? _rating;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminReviewsViewModel>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final vm = context.read<AdminReviewsViewModel>();
    await vm.setSearch(_search.text);
    if (!mounted) return;
    await vm.setRating(_rating);
  }

  Future<void> _confirmDelete(BuildContext context, AdminReview review) async {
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
    if (!success) {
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

    return AdminLayout(
      currentRoute: AdminRoutes.reviews,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Reviews', showBack: false),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AdminFilterBar(
                  controller: _search,
                  searchLabel: 'Search reviews',
                  search: _search.text,
                  onSearchChanged: (t) => _search.text = t,
                  filterLabel: 'Rating',
                  filterValue: _rating == null ? null : _rating.toString(),
                  filterItems: const [
                    AdminFilterOption(value: '1', label: '1 star'),
                    AdminFilterOption(value: '2', label: '2 stars'),
                    AdminFilterOption(value: '3', label: '3 stars'),
                    AdminFilterOption(value: '4', label: '4 stars'),
                    AdminFilterOption(value: '5', label: '5 stars'),
                  ],
                  onFilterChanged: (v) =>
                      setState(() => _rating = v == null ? null : int.tryParse(v)),
                  onSubmit: _apply,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: vm.isLoading && vm.reviews.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.error != null && vm.reviews.isEmpty
                    ? ErrorState(message: vm.error!, onRetry: _apply)
                    : Column(
                        children: [
                          AdminDataTable<AdminReview>(
                            rows: vm.reviews,
                            loadingMore: vm.isLoadingMore,
                            columns: [
                              AdminDataColumn<AdminReview>(
                                label: 'Item',
                                render: (r) => _CellMain(
                                  context,
                                  r.itemTitle,
                                  sub: 'by ${_reviewerLabel(r)}',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed(
                                        AdminRoutes.reviewDetail,
                                        arguments: r.id,
                                      ),
                                ),
                              ),
                              AdminDataColumn<AdminReview>(
                                label: 'Rating',
                                render: (r) => Text(
                                  '${r.rating} ★',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              AdminDataColumn<AdminReview>(
                                label: 'Created',
                                render: (r) => Text(
                                  Fmt.day(r.createdAt?.toIso8601String() ?? ''),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              AdminDataColumn<AdminReview>(
                                label: 'Actions',
                                render: (r) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => Navigator.of(context)
                                          .pushNamed(
                                            AdminRoutes.reviewDetail,
                                            arguments: r.id,
                                          ),
                                      borderRadius: BorderRadius.circular(8),
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Text(
                                          'View',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () =>
                                          _confirmDelete(context, r),
                                      borderRadius: BorderRadius.circular(8),
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Text(
                                          'Delete',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _Pager(
                            page: vm.page,
                            totalPages: (vm.total / vm.limit).ceil().clamp(1, 1000),
                            total: vm.total,
                            label: 'reviews',
                            onPageChanged: (p) async {
                              await vm.load();
                              for (var i = 1; i < p && vm.hasMore; i++) {
                                await vm.loadMore();
                              }
                            },
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _reviewerLabel(AdminReview r) => 'reviewee ${r.revieweeId}';
}

Widget _CellMain(BuildContext context, String title, {String? sub, VoidCallback? onTap}) {
  final scheme = Theme.of(context).colorScheme;
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: onTap != null ? AppColors.primary : scheme.onSurface,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        if (sub != null && sub.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ],
    ),
  );
}

/// Simple previous / next pager for admin list screens.
class _Pager extends StatelessWidget {
  final int page;
  final int totalPages;
  final int total;
  final String label;
  final ValueChanged<int> onPageChanged;

  const _Pager({
    required this.page,
    required this.totalPages,
    required this.total,
    this.label = 'records',
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          'Page $page of $totalPages  ·  $total $label',
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(width: 12),
        IconButton(
          onPressed: page > 1 ? () => onPageChanged(page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          onPressed: page < totalPages ? () => onPageChanged(page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}
