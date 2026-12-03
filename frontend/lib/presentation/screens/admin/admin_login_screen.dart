import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/viewmodels/auth_viewmodel.dart';
import '../../utils/validators.dart';
import '../../widgets/app_widgets.dart';

/// Administrator login screen — separate from the mobile login flow.
///
/// Authenticates against the same backend as the mobile app
/// (`POST /api/users/login` sets the httpOnly session cookies) but through
/// its own desktop/web portal UI. Only accounts whose `users.role = 'admin'`
/// may enter the dashboard; everyone else is logged back out with an
/// explanation.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _checkSession() async {
    final auth = context.read<AuthViewModel>();
    await auth.tryAutoLogin();
    if (!mounted) return;
    if (auth.isLoggedIn && auth.user?.role == 'admin') {
      Navigator.pushReplacementNamed(context, AdminRoutes.dashboard);
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final auth = context.read<AuthViewModel>();
      final ok = await auth.login(_email.text.trim(), _password.text);
      if (!mounted) return;
      if (ok && auth.user?.role == 'admin') {
        Navigator.pushReplacementNamed(context, AdminRoutes.dashboard);
      } else {
        await auth.logout();
        if (!mounted) return;
        setState(() {
          _error =
              'Only BorrowCircle administrators can sign in through this portal. '
              'This account does not have admin access.';
          _password.clear();
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Invalid email or password.';
        _password.clear();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _banner(ColorScheme scheme) {
    return SizedBox(
      height: 148,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/login-campus.jpg',
            fit: BoxFit.cover,
            errorBuilder: (context, _, _) => Container(
              color: scheme.primaryContainer,
              child: Icon(
                Icons.school_outlined,
                color: scheme.primary,
                size: 48,
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.12),
                  Colors.black.withValues(alpha: 0.52),
                ],
              ),
            ),
          ),
          Positioned(
            left: 20,
            bottom: 16,
            child: _pill(scheme),
          ),
        ],
      ),
    );
  }

  Widget _pill(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Admin Portal',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? scheme.surfaceContainerLowest : scheme.surfaceContainer,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: scheme.outlineVariant),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _banner(scheme),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.asset(
                                    'assets/icons/borrowcircle_icon.jpeg',
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, _, _) => Icon(
                                      Icons.admin_panel_settings_outlined,
                                      color: scheme.primary,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Welcome back',
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Sign in to manage BorrowCircle',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          if (_error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: scheme.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: scheme.error.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    color: scheme.error,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                        color: scheme.error,
                                        fontSize: 13,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppTextField(
                                  controller: _email,
                                  label: 'Admin email',
                                  hint: 'Enter your admin email',
                                  suffixIcon: Icons.mail_outline_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                  validator: Validators.email,
                                ),
                                const SizedBox(height: 18),
                                AppTextField(
                                  controller: _password,
                                  label: 'Password',
                                  hint: 'Enter your password',
                                  isPassword: true,
                                  validator: Validators.password,
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  height: 52,
                                  child: PrimaryButton(
                                    text: 'Sign in',
                                    isLoading: _loading,
                                    onPressed: _loading ? null : _login,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 16,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Restricted access for BorrowCircle administrators.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
