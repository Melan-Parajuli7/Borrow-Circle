import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import 'presentation/theme/app_theme.dart';
import 'presentation/routes/app_routes.dart';
import 'presentation/routes/admin_routes.dart';
import 'presentation/screens/admin/admin_login_screen.dart';
import 'presentation/viewmodels/account_viewmodel.dart';

/// Root [StatelessWidget] of the BorrowCircle app.
///
/// Configures [MaterialApp] with the app theme, the initial route, and the
/// named route table defined in [AppRoutes]. The active theme mode is driven
/// by [AccountViewModel] so the user's appearance preference is applied
/// app-wide.
class BorrowCircleApp extends StatelessWidget {
  /// Creates a [BorrowCircleApp] with an optional [key].
  const BorrowCircleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Selector<AccountViewModel, String>(
      selector: (_, account) => account.themeMode,
      builder: (context, themeMode, _) {
        final mode = themeMode == 'light'
            ? ThemeMode.light
            : themeMode == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;

        // The status bar icons (clock, battery, signal) have to contrast with
        // whatever the app draws behind them. Nothing in the app sets an
        // overlay style, so on a dark scaffold the platform default — dark
        // icons — made the whole status bar unreadable. Deriving it from the
        // *resolved* brightness keeps it right for an explicit choice and for
        // "follow the phone".
        final brightness = mode == ThemeMode.dark
            ? Brightness.dark
            : mode == ThemeMode.light
            ? Brightness.light
            : MediaQuery.platformBrightnessOf(context);

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: MaterialApp(
            title: 'Borrow Circle',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            // The web build uses the browser path so /admin opens the admin
            // portal while / continues to open the mobile app. Computed once
            // from the current URL so a session-restore rebuild cannot flip an
            // admin path back to the mobile splash.
            initialRoute: kIsWeb && Uri.base.path.startsWith(AdminRoutes.root)
                ? Uri.base.path
                : AppRoutes.splash,
            routes: {...AppRoutes.routes, if (kIsWeb) ...AdminRoutes.routes},
            // Resolve the web-only admin root and show a fallback for unknown
            // routes.
            onGenerateRoute: (settings) {
              if (kIsWeb && settings.name == AdminRoutes.root) {
                return MaterialPageRoute(
                  builder: (_) => const AdminLoginScreen(),
                );
              }
              return MaterialPageRoute(
                builder: (_) =>
                    const Scaffold(body: Center(child: Text('Page not found'))),
              );
            },
          ),
        );
      },
    );
  }
}
