import 'package:flutter/material.dart';

import '../../../core/constants/app_static.dart';
import '../../../core/constants/colors.dart';

/// Coloured chip for a status, condition, or role value.
///
/// Resolves its background / foreground through [ColorScheme.statusColors],
/// so the chip stays readable in light and dark appearances.
class AdminBadge extends StatelessWidget {
  /// The status string to render (e.g. 'pending', 'active', 'admin').
  final String status;

  /// Optional text override (defaults to a prettified [status]).
  final String? textOverride;

  /// Optional leading icon inside the chip.
  final IconData? icon;

  /// Optional background colour override.
  final Color? bgOverride;

  /// Optional foreground colour override.
  final Color? fgOverride;

  /// Whether to render a small coloured status dot before the label.
  final bool showDot;

  const AdminBadge({
    super.key,
    required this.status,
    this.textOverride,
    this.icon,
    this.bgOverride,
    this.fgOverride,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final (schemeBg, schemeFg) = Theme.of(context).colorScheme.statusColors(status);
    final bg = bgOverride ?? schemeBg;
    final fg = fgOverride ?? schemeFg;
    final label = textOverride ?? AppStatic.pretty(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.18), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ] else if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
