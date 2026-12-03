import 'package:flutter/material.dart';

/// One labelled row inside an [AdminDetailCard].
class AdminDetailRow extends StatelessWidget {
  /// Label shown on the left.
  final String label;

  /// Value shown on the right — typically a [Text], but any widget works.
  final Widget value;

  /// Extra helping line under the label (e.g. "Takes effect on next login").
  final String? subtitle;

  const AdminDetailRow({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 3,
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: scheme.onSurface,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: value,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only details of one record, shown as labelled rows inside a bordered card.
///
/// Used by the admin detail screens (user, item, request, loan, review).
class AdminDetailCard extends StatelessWidget {
  /// Optional section header shown at the top of the card.
  final String? title;

  /// Optional icon shown beside [title].
  final IconData? icon;

  /// The rows to show.
  final List<AdminDetailRow> rows;

  const AdminDetailCard({
    super.key,
    this.title,
    this.icon,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: scheme.primary),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: scheme.outlineVariant, height: 1),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    Divider(
                      color: scheme.outlineVariant.withValues(alpha: 0.65),
                      height: 1,
                    ),
                  rows[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
