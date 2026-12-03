import 'package:flutter/material.dart';

import '../../../core/constants/colors.dart';

/// Tappable main cell of an admin table row: bold title with an optional
/// muted sub-line underneath, coloured as a link when [onTap] is set.
class AdminCellMain extends StatelessWidget {
  final String title;
  final String? sub;
  final VoidCallback? onTap;

  const AdminCellMain({
    super.key,
    required this.title,
    this.sub,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
          if (sub != null && sub!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              sub!,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ],
        ],
      ),
    );
  }
}

/// Simple previous / next pager for admin list screens.
class AdminPager extends StatelessWidget {
  final int page;
  final int totalPages;
  final int total;
  final String label;
  final ValueChanged<int> onPageChanged;

  const AdminPager({
    super.key,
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
