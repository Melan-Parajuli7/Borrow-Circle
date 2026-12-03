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
            // The splash screen performs the session check and redirects to
            // either Home or Welcome accordingly.
            initialRoute: AppRoutes.splash,
            routes: {
              ...AppRoutes.routes,
              // Web-only admin dashboard; no mobile navigation entry points
              // to these routes, so the phone UI is unchanged.
              ...AdminRoutes.routes,
            },
            // Fallback for any route not declared in [AppRoutes.routes].
            onGenerateRoute: (settings) {
              // The admin dashboard root redirects to the admin login screen;
              // the login screen itself redirects already-signed-in admins
              // straight to the dashboard.
              if (settings.name == AdminRoutes.root) {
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
