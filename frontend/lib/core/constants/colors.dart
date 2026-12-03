import 'package:flutter/material.dart';

/// Colors taken from the Figma palette (BorrowCircle_UI.pdf).
///
/// These are the **light** appearance values and are only meant as the source
/// of the light [ColorScheme] in `app_theme.dart`. Widgets must never read
/// them directly: on a dark surface they paint the light values and the text
/// becomes invisible. Use `Theme.of(context).colorScheme` (or
/// [StatusColorsX.statusColors] below) so every colour follows the active
/// appearance instead.
class AppColors {
  AppColors._();

  // Primary (teal)
  static const primary = Color(0xFF0F766E);
  static const primaryHover = Color(0xFF0E6A63);
  static const primaryLight = Color(0xFFE7F1F1);
  static const primaryLightActive = Color(0xFFB5D5D2);

  // Secondary (green)
  static const secondary = Color(0xFF10B981);
  static const secondaryLight = Color(0xFFE7F8F2);

  // Tertiary (amber)
  static const tertiary = Color(0xFFF59E0B);
  static const tertiaryLight = Color(0xFFFEF5E7);
  static const tertiaryDark = Color(0xFFB87708);

  // Neutral
  static const background = Colors.white;
  static const surface = Color(0xFFEFF4F3); // segmented control background
  static const border = Color(0xFFE2EAE8);
  static const textDark = Color(
    0xFF052927,
  ); // "Primary darker" - used for titles
  static const textGrey = Color(0xFF5F7370);

  // Dark mode variants
  static const backgroundDark = Color(0xFF0B1916);
  static const surfaceDark = Color(0xFF122420);
  static const borderDark = Color(0xFF243E38);
  static const textLight = Colors.white;
  static const textMutedDark = Color(0xFF9CB4AE);

  static const error = Color(0xFFDC2626);
  static const errorLight = Color(0xFFFDECEC);

  /// Background + text color for a status chip.
  ///
  /// Light-appearance only — kept for reference and for callers that are
  /// already inside a known-bright context. Widgets should use
  /// [StatusColorsX.statusColors], which resolves through the live
  /// [ColorScheme] and therefore also works in dark mode.
  static (Color bg, Color fg) statusColors(String status) {
    switch (status) {
      case 'approved':
      case 'on_loan':
      case 'active':
      case 'returned':
        return (primaryLight, primary);
      case 'pending':
      case 'awaiting_handover':
        return (tertiaryLight, tertiaryDark);
      case 'rejected':
      case 'overdue':
        return (errorLight, error);
      default: // cancelled, unknown
        return (surface, textGrey);
    }
  }
}

/// Theme-aware counterpart of [AppColors.statusColors].
///
/// Every role is resolved from the live [ColorScheme] with the same slot the
/// light palette used, so a chip keeps a readable pair in both appearances:
///   * `primaryLight`  -> `primaryContainer`   (#E7F1F1 / #0A3D39)
///   * `tertiaryLight` -> `tertiaryContainer`  (#FEF5E7 / #78350F) with
///     `onTertiaryContainer` (#B87708 / #FDE68A) as its text
///   * `errorLight`    -> `errorContainer`     (#FDECEC / #7F1D1D)
///   * `surface` + `textGrey` -> `surfaceContainer` + `onSurfaceVariant`
extension StatusColorsX on ColorScheme {
  /// Background + text pair for a status chip.
  (Color bg, Color fg) statusColors(String status) {
    switch (status) {
      case 'approved':
      case 'on_loan':
      case 'active':
      case 'returned':
      case 'available':
      case 'new':
      case 'like_new':
      case 'good':
      case 'read':
        return (primaryContainer, primary);
      case 'admin':
        return (primaryContainer, primary);
      case 'pending':
      case 'awaiting_handover':
      case 'borrowed':
      case 'fair':
      case 'unread':
        return (tertiaryContainer, onTertiaryContainer);
      case 'rejected':
      case 'overdue':
      case 'suspended':
      case 'poor':
        return (errorContainer, error);
      case 'unavailable':
      case 'user':
      default: // cancelled, unknown
        return (surfaceContainer, onSurfaceVariant);
    }
  }
}
