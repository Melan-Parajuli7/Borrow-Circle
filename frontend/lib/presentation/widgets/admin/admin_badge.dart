import 'package:flutter/material.dart';

import '../../../core/constants/colors.dart';

/// Coloured chip for a status or role value.
///
/// Resolves its background / foreground through
/// [ColorScheme.statusColors], so the chip stays readable in light and dark
/// appearances: teal for active-ish states, amber for pending, red for
/// rejected/overdue, muted for everything else.
class AdminBadge extends StatelessWidget {
  /// The status string to render (e.g. 'pending', 'active', 'admin').
  final String status;

  /// Optional text override (defaults to a prettified [status]).
  final String? textOverride;

  const AdminBadge({super.key, required this.status, this.textOverride});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = Theme.of(context).colorScheme.statusColors(status);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          textOverride ?? status.replaceAll('_', ' '),
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
