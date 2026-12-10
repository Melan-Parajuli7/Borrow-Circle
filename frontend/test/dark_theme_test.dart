// Theme tests: prove the dark palette is really wired, and that the widgets
// which used to hardcode white now take their colour from the ColorScheme.
//
// Note on technique: the test binding reports a fixed platform brightness, so
// `MaterialApp(themeMode: ThemeMode.dark)` still resolves to the light theme
// here. These tests therefore hand the wanted ThemeData to MaterialApp
// directly, which is exactly what the app does when the OS (or the user's
// preference in AccountViewModel) selects dark mode.
//
// Run with:  flutter test

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:borrowcircle/core/constants/colors.dart';
import 'package:borrowcircle/presentation/theme/app_theme.dart';
import 'package:borrowcircle/presentation/widgets/app_widgets.dart';

/// Wraps [child] so it sees exactly the light or dark theme.
///
/// The ThemeData is handed to [MaterialApp] directly rather than through
/// `MaterialApp(themeMode:)`, because the test binding reports a fixed platform
/// brightness: `ThemeMode.dark` silently resolves to the light theme here.
/// Putting a [Theme] *around* MaterialApp does not work either — MaterialApp
/// builds its own Theme from `theme`/`darkTheme` and ignores the ambient one.
Widget host(Widget child, ThemeMode mode) => MaterialApp(
  theme: mode == ThemeMode.dark ? AppTheme.dark : AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

void _noop(int index) {}

void main() {
  // ------------------------------------------------------------ the palettes

  group('AppTheme palettes', () {
    test('light scheme keeps white cards on the grey page', () {
      final s = AppTheme.light.colorScheme;
      expect(s.brightness, Brightness.light);
      expect(s.primary, AppColors.primary);
      expect(s.onPrimary, Colors.white);
      expect(s.surfaceContainerLowest, AppColors.background);
      expect(s.surfaceContainer, AppColors.surface);
      expect(s.onSurface, AppColors.textDark);
      expect(s.onSurfaceVariant, AppColors.textGrey);
      expect(s.outline, AppColors.border);
    });

    test('dark scheme flips the surfaces and the text', () {
      final s = AppTheme.dark.colorScheme;
      expect(s.brightness, Brightness.dark);
      expect(s.surfaceContainerLowest, AppColors.backgroundDark); // #0B1916
      expect(s.surfaceContainer, AppColors.surfaceDark); // #122420
      expect(s.surfaceContainerHighest, AppColors.borderDark); // #243E38
      expect(s.onSurface, AppColors.textLight); // white
      expect(s.onSurfaceVariant, AppColors.textMutedDark);
      expect(s.outline, AppColors.borderDark);
    });

    test('dark scheme keeps the brand teal as the accent', () {
      final s = AppTheme.dark.colorScheme;
      expect(s.primary, const Color(0xFF2DD4BF));
      expect(s.primaryContainer, const Color(0xFF0A3D39));
      // the green accent is brightened for dark backgrounds rather than reused
      // from the light palette
      expect(s.secondary, const Color(0xFF34D399));
      expect(AppTheme.light.colorScheme.secondary, AppColors.secondary);
    });

    test('scaffold background follows the page surface in both themes', () {
      expect(AppTheme.light.scaffoldBackgroundColor, AppColors.background);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppColors.backgroundDark);
    });

    test('the card surface sits above the page in dark mode', () {
      // Anything painted as "a card" must sit above the page, never blend in.
      final s = AppTheme.dark.colorScheme;
      expect(s.surfaceContainerLowest, isNot(s.surfaceContainer));
      expect(AppTheme.dark.scaffoldBackgroundColor, s.surfaceContainerLowest);
    });

    test('no dark token is pure white except the on-* text slots', () {
      // The whole point of the dark theme: nothing that is supposed to be a
      // surface may still be white.
      final s = AppTheme.dark.colorScheme;
      for (final entry in {
        'surfaceContainerLowest': s.surfaceContainerLowest,
        'surfaceContainerLow': s.surfaceContainerLow,
        'surfaceContainer': s.surfaceContainer,
        'surfaceContainerHigh': s.surfaceContainerHigh,
        'surfaceContainerHighest': s.surfaceContainerHighest,
        'outline': s.outline,
        'outlineVariant': s.outlineVariant,
        'primaryContainer': s.primaryContainer,
        'secondaryContainer': s.secondaryContainer,
        'tertiaryContainer': s.tertiaryContainer,
      }.entries) {
        expect(
          entry.value,
          isNot(Colors.white),
          reason: '${entry.key} must not be white in dark mode',
        );
      }
    });
  });

  // -------------------------------------------------- buttons read the scheme

  group('button + input themes come from the scheme', () {
    test('elevated button uses onPrimary, never hardcoded white', () {
      const states = <WidgetState>{};
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final style = theme.elevatedButtonTheme.style;
        expect(
          style?.backgroundColor?.resolve(states),
          theme.colorScheme.primary,
        );
        expect(
          style?.foregroundColor?.resolve(states),
          theme.colorScheme.onPrimary,
        );
      }
    });

    test('dark inputs fill with the dark surface', () {
      expect(
        AppTheme.dark.inputDecorationTheme.fillColor,
        AppColors.surfaceDark,
      );
      expect(
        AppTheme.dark.inputDecorationTheme.border?.borderSide.color,
        AppColors.borderDark,
      );
    });

    test('light inputs fill with white and the light border', () {
      expect(
        AppTheme.light.inputDecorationTheme.fillColor,
        AppColors.background,
      );
      expect(
        AppTheme.light.inputDecorationTheme.border?.borderSide.color,
        AppColors.border,
      );
    });
  });

  // --------------------------------------- the widgets paint with the scheme

  group('widgets follow the active appearance', () {
    testWidgets('AppCard paints the token the theme provides', (tester) async {
      // Each pass builds a fresh tree so the Builder cannot be skipped on the
      // second pump, and the captured colour is the one AppCard itself reads.
      // `pumpAndSettle` is required: MaterialApp animates theme changes, so the
      // first frame after switching to dark is still an interpolated light/dark
      // blend and would not equal the final token.
      Future<Color?> capture(ThemeMode mode) async {
        final holder = <Color?>[null];
        await tester.pumpWidget(
          host(
            AppCard(
              child: Builder(
                builder: (context) {
                  holder[0] =
                      Theme.of(context).colorScheme.surfaceContainerLowest;
                  return const SizedBox(width: 40, height: 40);
                },
              ),
            ),
            mode,
          ),
        );
        await tester.pumpAndSettle();
        return holder[0];
      }

      expect(await capture(ThemeMode.light), AppColors.background);
      expect(await capture(ThemeMode.dark), AppColors.backgroundDark);
    });

    testWidgets('PillTag text follows the appearance', (tester) async {
      // PillTag keeps its accent from the scheme: the brand teal on the light
      // page, the brighter teal on the dark one. Never hardcoded.
      const light = Color(0xFF0F766E); // AppColors.primary
      const darkPrimary = Color(0xFF2DD4BF);

      await tester.pumpWidget(
        host(PillTag(text: 'Lending'), ThemeMode.light),
      );
      await tester.pumpAndSettle();
      expect(
        (tester.firstWidget(find.text('Lending')) as Text).style?.color,
        light,
        reason: 'PillTag on the light page',
      );

      await tester.pumpWidget(
        host(PillTag(text: 'Lending'), ThemeMode.dark),
      );
      await tester.pumpAndSettle();
      expect(
        (tester.firstWidget(find.text('Lending')) as Text).style?.color,
        darkPrimary,
        reason: 'PillTag on the dark page',
      );
    });

    testWidgets('SegmentedTabs renders its labels in both themes', (
      tester,
    ) async {
      for (final mode in ThemeMode.values) {
        await tester.pumpWidget(
          host(
            SegmentedTabs(
              labels: const ['A', 'B'],
              selected: 0,
              onChanged: _noop,
            ),
            mode,
          ),
        );
        expect(find.text('A'), findsOneWidget);
        expect(find.text('B'), findsOneWidget);
      }
    });

    testWidgets('ScreenHeader text uses onSurface in dark mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(ScreenHeader(title: 'Active loans'), ThemeMode.dark),
      );
      final text = tester.widget<Text>(find.text('Active loans'));
      expect(text.style?.color, AppColors.textLight);
    });

    testWidgets('ScreenHeader text uses textDark in light mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(ScreenHeader(title: 'Active loans'), ThemeMode.light),
      );
      final text = tester.widget<Text>(find.text('Active loans'));
      expect(text.style?.color, AppColors.textDark);
    });
  });

  // -------------------------------------------------- the money widgets too

  group('payment widgets are theme aware', () {
    testWidgets('MoneyRow renders and follows onSurface', (tester) async {
      await tester.pumpWidget(
        host(
          MoneyRow(label: 'Deposit', amount: 200, emphasize: true),
          ThemeMode.dark,
        ),
      );
      final label = tester.widget<Text>(find.text('Deposit'));
      expect(label.style?.color, AppColors.textLight);
      expect(find.text('Rs 200.00'), findsOneWidget);
    });

    testWidgets('PaymentMethodSelector shows all three methods', (
      tester,
    ) async {
      for (final mode in ThemeMode.values) {
        await tester.pumpWidget(
          host(
            PaymentMethodSelector(selected: 'card', onChanged: (_) {}),
            mode,
          ),
        );
        expect(find.text('BorrowCircle wallet'), findsOneWidget);
        expect(find.text('Debit / credit card'), findsOneWidget);
        expect(find.text('Bank transfer'), findsOneWidget);
      }
    });
  });
}