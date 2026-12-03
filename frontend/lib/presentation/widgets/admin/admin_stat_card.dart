import 'package:flutter/material.dart';

/// One headline counter of the admin dashboard.
///
/// Shows a big [value] with a [label] above it, an icon badge on the top
/// right, an optional smaller [hint] underneath, and an optional [progress]
/// bar (0.0..1.0) for ratio visualization. When [onTap] is provided the card
/// acts as a quick-jump link.
class AdminStatCard extends StatelessWidget {
  /// Label shown above the value.
  final String label;

  /// Big headline number.
  final String value;

  /// Optional smaller hint under the value.
  final String? hint;

  /// Icon painted inside the top-right badge.
  final IconData icon;

  /// Optional tap handler to navigate directly to the corresponding section.
  final VoidCallback? onTap;

  /// Optional accent colour for the icon badge (defaults to `scheme.primary`).
  final Color? accentColor;

  /// Optional container colour for the icon badge (defaults to `scheme.primaryContainer`).
  final Color? accentContainerColor;

  /// Highlights the hint text using [accentColor] when true (e.g. attention needed).
  final bool highlightHint;

  /// Optional ratio indicator (0.0 to 1.0) painted along the bottom.
  final double? progress;

  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon = Icons.info_outline,
    this.onTap,
    this.accentColor,
    this.accentContainerColor,
    this.highlightHint = false,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = accentColor ?? scheme.primary;
    final container = accentContainerColor ?? scheme.primaryContainer;

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: scheme.primary.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: container,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: -0.5,
                  color: scheme.onSurface,
                ),
              ),
              if (hint != null && hint!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hint!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              highlightHint ? FontWeight.w600 : FontWeight.w500,
                          color: highlightHint ? accent : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (onTap != null)
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                  ],
                ),
              ],
              if (progress != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 4,
                    color: accent,
                    backgroundColor: scheme.surfaceContainer,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
