import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/colors.dart';

/// One theme for the whole app. Use it in MaterialApp(theme: AppTheme.light).
class AppTheme {
  AppTheme._();

  static final _radius = BorderRadius.circular(16);

  static OutlineInputBorder _border(Color c, [double w = 1]) =>
      OutlineInputBorder(
        borderRadius: _radius,
        borderSide: BorderSide(color: c, width: w),
      );

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: _lightScheme,
    scaffoldBackgroundColor: _lightScheme.surfaceContainerLowest,
    cardColor: _lightScheme.surfaceContainerLowest,
    hoverColor: AppColors.primary.withValues(alpha: 0.08),

    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textDark,
      // dark icons on the white app bar
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.background,
      hintStyle: const TextStyle(color: AppColors.textGrey),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: _border(AppColors.border),
      enabledBorder: _border(AppColors.border),
      focusedBorder: _border(AppColors.primary, 1.5),
      errorBorder: _border(AppColors.error),
      focusedErrorBorder: _border(AppColors.error, 1.5),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        // read from the scheme so the button never disagrees with the palette
        backgroundColor: _lightScheme.primary,
        foregroundColor: _lightScheme.onPrimary,
        disabledBackgroundColor: _lightScheme.primaryContainer,
        disabledForegroundColor: _lightScheme.onPrimaryContainer,
        elevation: 0,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: _radius),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        overlayColor: Colors.white12,
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _lightScheme.primary,
        minimumSize: const Size.fromHeight(56),
        side: BorderSide(color: _lightScheme.outline),
        shape: RoundedRectangleBorder(borderRadius: _radius),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        overlayColor: _lightScheme.primary.withValues(alpha: 0.1),
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _lightScheme.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        overlayColor: _lightScheme.primary.withValues(alpha: 0.1),
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        overlayColor: AppColors.primary.withValues(alpha: 0.1),
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    floatingActionButtonTheme: FloatingActionButtonThemeData(
      hoverColor: Colors.white.withValues(alpha: 0.12),
    ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Colors.transparent,
      height: 70,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.textGrey,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.textGrey,
        ),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  /// The palette the whole app draws from, written out instead of generated.
  ///
  /// `ColorScheme.fromSeed` picks its own relatives for every slot, which
  /// quietly overrode the BorrowCircle brand colours (and, in dark mode,
  /// produced a grey-teal that clashed with the Figma). Spelling the scheme
  /// out keeps light and dark consistent with [AppColors].
  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.primaryLight,
    onPrimaryContainer: AppColors.primary,
    primaryFixed: AppColors.primary,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.secondaryLight,
    onSecondaryContainer: AppColors.secondary,
    secondaryFixed: AppColors.secondary,
    tertiary: AppColors.tertiary,
    onTertiary: Colors.white,
    tertiaryContainer: AppColors.tertiaryLight,
    onTertiaryContainer: AppColors.tertiaryDark,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorLight,
    onErrorContainer: AppColors.error,
    surface: AppColors.background,
    onSurface: AppColors.textDark,
    surfaceContainerLowest: AppColors.background,
    surfaceContainerLow: AppColors.background,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surface,
    surfaceContainerHighest: AppColors.surface,
    onSurfaceVariant: AppColors.textGrey,
    outline: AppColors.border,
    outlineVariant: AppColors.border,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: AppColors.textDark,
    onInverseSurface: Colors.white,
    inversePrimary: AppColors.primary,
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF2DD4BF),
    onPrimary: Color(0xFF04211E),
    primaryContainer: Color(0xFF0A3D39),
    onPrimaryContainer: Color(0xFF99F6E4),
    primaryFixed: Color(0xFF2DD4BF),
    secondary: Color(0xFF34D399),
    onSecondary: Color(0xFF04211E),
    secondaryContainer: Color(0xFF064E3B),
    onSecondaryContainer: Color(0xFFA7F3D0),
    secondaryFixed: Color(0xFF34D399),
    tertiary: Color(0xFFFBBF24),
    onTertiary: Color(0xFF3B2506),
    tertiaryContainer: Color(0xFF78350F),
    onTertiaryContainer: Color(0xFFFDE68A),
    error: Color(0xFFF87171),
    onError: Color(0xFF450A0A),
    errorContainer: Color(0xFF7F1D1D),
    onErrorContainer: Color(0xFFFECACA),
    surface: AppColors.surfaceDark,
    onSurface: AppColors.textLight,
    surfaceContainerLowest: AppColors.backgroundDark,
    surfaceContainerLow: AppColors.backgroundDark,
    surfaceContainer: AppColors.surfaceDark,
    surfaceContainerHigh: AppColors.surfaceDark,
    surfaceContainerHighest: AppColors.borderDark,
    onSurfaceVariant: AppColors.textMutedDark,
    outline: AppColors.borderDark,
    outlineVariant: AppColors.borderDark,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: AppColors.background,
    onInverseSurface: AppColors.textDark,
    inversePrimary: AppColors.primary,
  );

  /// Dark counterpart of [light], using the same [AppColors] dark palette.
  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: _darkScheme,
    scaffoldBackgroundColor: AppColors.backgroundDark,
    hoverColor: AppColors.primary.withValues(alpha: 0.18),

    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surfaceDark,
      foregroundColor: AppColors.textLight,
      // light icons so the clock / battery / signal stay readable on the dark
      // app bar
      systemOverlayStyle: SystemUiOverlayStyle.light,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: _darkScheme.surfaceContainer,
      hintStyle: const TextStyle(color: AppColors.textMutedDark),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: _border(_darkScheme.outline),
      enabledBorder: _border(_darkScheme.outline),
      focusedBorder: _border(_darkScheme.primary, 1.5),
      errorBorder: _border(_darkScheme.error),
      focusedErrorBorder: _border(_darkScheme.error, 1.5),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        // read from the scheme so the button never disagrees with the palette
        backgroundColor: _darkScheme.primary,
        foregroundColor: _darkScheme.onPrimary,
        disabledBackgroundColor: _darkScheme.primaryContainer,
        disabledForegroundColor: _darkScheme.onPrimaryContainer,
        elevation: 0,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: _radius),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        overlayColor: Colors.white12,
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _darkScheme.primary,
        minimumSize: const Size.fromHeight(56),
        side: BorderSide(color: _darkScheme.outline),
        shape: RoundedRectangleBorder(borderRadius: _radius),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        overlayColor: _darkScheme.primary.withValues(alpha: 0.18),
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _darkScheme.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        overlayColor: _darkScheme.primary.withValues(alpha: 0.18),
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        overlayColor: AppColors.primary.withValues(alpha: 0.18),
      ).copyWith(mouseCursor: WidgetStateMouseCursor.clickable),
    ),

    floatingActionButtonTheme: FloatingActionButtonThemeData(
      hoverColor: Colors.white.withValues(alpha: 0.12),
      mouseCursor: WidgetStateMouseCursor.clickable,
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: _darkScheme.surfaceContainer,
      indicatorColor: Colors.transparent,
      height: 70,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? _darkScheme.primary
              : _darkScheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.textMutedDark,
        ),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
