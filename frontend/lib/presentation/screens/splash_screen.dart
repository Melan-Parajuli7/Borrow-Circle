import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/app_widgets.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/fingerprint_viewmodel.dart';
import './auth_screen.dart';
import './home_screen.dart';
import './welcome_screen.dart';

/// Initial splash screen that checks for an existing session.
///
/// Waits for the session restore and a minimum display time so the logo is
/// visible, then navigates to the home screen if logged in or the welcome
/// screen otherwise.
class SplashScreen extends StatefulWidget {
  /// Creates a [SplashScreen] with an optional [key].
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  /// Waits for the login check AND at least 1.5 seconds so the logo is visible,
  /// then navigates to home or welcome.
  Future<void> _start() async {
    final authViewModel = context.read<AuthViewModel>();
    final fingerprintViewModel = context.read<FingerprintViewModel>();

    await Future.wait([
      authViewModel.tryAutoLogin(),
      Future.delayed(const Duration(milliseconds: 1500)),
    ]);

    if (!mounted) return;
    if (authViewModel.isLoggedIn) {
      await fingerprintViewModel.load();
      if (!mounted) return;
      if (fingerprintViewModel.enabled) {
        final unlocked = await fingerprintViewModel.authenticate();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                unlocked ? const HomeScreen() : const AuthScreen(),
          ),
        );
        return;
      }
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => authViewModel.isLoggedIn
            ? const HomeScreen()
            : const WelcomeScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 130),
            const SizedBox(height: 60),
            SizedBox(
              height: 44,
              width: 44,
              child: CircularProgressIndicator(
                strokeWidth: 4,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 40),
            Text(
              'Loading Your Circle .....',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Just a moment, We are getting ready',
              style: TextStyle(fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
