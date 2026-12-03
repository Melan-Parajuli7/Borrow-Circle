import 'package:flutter/material.dart';

/// One labelled row inside an [AdminDetailCard].
class AdminDetailRow extends StatelessWidget {
  /// Label shown on the left.
  final String label;

  /// Value shown on the right — typically a [Text], but any widget works.
  final Widget value;

  /// Extra helping line under the label (e.g. "Rs 1,000 deposit").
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
      padding: const EdgeInsets.symmetric(vertical: 6),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 3,
            child: value,
          ),
        ],
      ),
    );
  }
}

/// Read-only details of one record, shown as labelled rows inside a card.
///
/// Used by the admin detail screens (user, item, request, loan, review,
/// support chat).
class AdminDetailCard extends StatelessWidget {
  /// The rows to show.
  final List<AdminDetailRow> rows;

  const AdminDetailCard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...rows.map(
              (row) => row,
            ),
            if (rows.isNotEmpty)
              Divider(color: scheme.outlineVariant.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}
