import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/admin_review.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_reviews_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_cell_main.dart';
import '../../widgets/admin/admin_data_table.dart';
import '../../widgets/admin/admin_filter_bar.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Admin reviews screen: every review with rating/search filters, plus delete
/// for moderation.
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

  Future<void> _clear() async {
    setState(() {
      _search.clear();
      _rating = null;
    });
    await _apply();
  }

  void _openDetail(AdminReview r) {
    Navigator.of(context).pushNamed(AdminRoutes.reviewDetail, arguments: r.id);
  }

  Future<void> _confirmDelete(AdminReview review) async {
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
    final vm = context.read<AdminReviewsViewModel>();
    final success = await vm.removeReview(review.id);
    if (!mounted) return;
    if (!success) {
      showSnack(
        context,
        vm.error ?? 'Failed to delete review',
        isError: true,
      );
    } else {
      showSnack(context, 'Review deleted');
    }
  }

  String _participantsLabel(AdminReview r) {
    final reviewer = r.reviewerName ?? 'User #${r.reviewerId}';
    final reviewee = r.revieweeName ?? 'User #${r.revieweeId}';
    return '$reviewer → $reviewee';
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminReviewsViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return AdminLayout(
      currentRoute: AdminRoutes.reviews,
      body: AdminGate(
        child: SafeArea(
          child: Column(
            children: [
              AdminPageHeader(
                title: 'Reviews',
                subtitle: 'Moderate ratings and comments across completed loans',
                badge: vm.total > 0
                    ? AdminBadge(
                        status: 'user',
                        textOverride: '${Fmt.count(vm.total)} reviews',
                      )
                    : null,
                trailing: AdminRefreshButton(
                  loading: vm.isLoading,
                  onPressed: () => vm.goToPage(vm.page),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pad, 18, pad, 20),
                  child: Column(
                    children: [
                      AdminFilterBar(
                        controller: _search,
                        searchLabel: 'Search by item or user…',
                        search: _search.text,
                        onSearchChanged: (_) {},
                        filterLabel: 'Rating',
                        filterValue: _rating?.toString(),
                        filterItems: const [
                          AdminFilterOption(value: '5', label: '5 stars'),
                          AdminFilterOption(value: '4', label: '4 stars'),
                          AdminFilterOption(value: '3', label: '3 stars'),
                          AdminFilterOption(value: '2', label: '2 stars'),
                          AdminFilterOption(value: '1', label: '1 star'),
                        ],
                        onFilterChanged: (v) {
                          setState(
                            () => _rating = v == null ? null : int.tryParse(v),
                          );
                          _apply();
                        },
                        hasActiveFilters: vm.hasActiveFilters,
                        onClear: _clear,
                        onSubmit: _apply,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: vm.isLoading && vm.reviews.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : vm.error != null && vm.reviews.isEmpty
                            ? ErrorState(message: vm.error!, onRetry: _apply)
                            : AdminDataTable<AdminReview>(
                                rows: vm.reviews,
                                loadingMore: vm.isLoading,
                                emptyMessage: 'No reviews match your filters.',
                                onRowTap: _openDetail,
                                minWidth: 700,
                                columns: [
                                  AdminDataColumn<AdminReview>(
                                    label: 'Item & participants',
                                    flex: 3,
                                    render: (r) => AdminCellMain(
                                      title: r.itemTitle,
                                      sub: _participantsLabel(r),
                                      onTap: () => _openDetail(r),
                                    ),
                                  ),
                                  AdminDataColumn<AdminReview>(
                                    label: 'Rating',
                                    flex: 2,
                                    render: (r) => AdminBadge(
                                      status: r.rating <= 2 ? 'poor' : 'fair',
                                      icon: Icons.star_rounded,
                                      textOverride: '${r.rating} / 5',
                                      bgOverride: r.rating <= 2
                                          ? scheme.errorContainer
                                          : scheme.tertiaryContainer,
                                      fgOverride: r.rating <= 2
                                          ? scheme.error
                                          : scheme.onTertiaryContainer,
                                    ),
                                  ),
                                  AdminDataColumn<AdminReview>(
                                    label: 'Comment',
                                    flex: 3,
                                    render: (r) => Text(
                                      (r.comment == null ||
                                              r.comment!.trim().isEmpty)
                                          ? '—'
                                          : r.comment!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminReview>(
                                    label: 'Created',
                                    flex: 2,
                                    render: (r) => Text(
                                      Fmt.day(
                                        r.createdAt?.toIso8601String() ?? '',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  AdminDataColumn<AdminReview>(
                                    label: 'Actions',
                                    flex: 2,
                                    alignment: Alignment.centerRight,
                                    render: (r) => Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      alignment: WrapAlignment.end,
                                      children: [
                                        AdminRowActionButton(
                                          label: 'View',
                                          onTap: () => _openDetail(r),
                                        ),
                                        AdminRowActionButton(
                                          label: 'Delete',
                                          icon: Icons.delete_outline_rounded,
                                          color: scheme.error,
                                          onTap: () => _confirmDelete(r),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                footer: AdminPager(
                                  page: vm.page,
                                  totalPages: (vm.total / vm.limit)
                                      .ceil()
                                      .clamp(1, 1000),
                                  total: vm.total,
                                  label: 'reviews',
                                  onPageChanged: vm.goToPage,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
