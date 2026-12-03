import 'package:flutter/material.dart';

import '../../../core/constants/colors.dart';

/// One headline counter of the admin dashboard.
///
/// Shows a big [value] with a [label] above it and an optional smaller
/// [hint] underneath (e.g. "3 admins" or "all read").
class AdminStatCard extends StatelessWidget {
  /// Label shown above the value.
  final String label;

  /// Big headline number.
  final String value;

  /// Optional smaller hint under the value.
  final String? hint;

  /// Icon painted on the top right of the card.
  final IconData icon;

  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon = Icons.info_outline,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Icon(icon, color: AppColors.primary, size: 20),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            if (hint != null && hint!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                hint!,
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
