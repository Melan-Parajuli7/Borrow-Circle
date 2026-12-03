import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/viewmodels/auth_viewmodel.dart';
import '../../utils/validators.dart';
import '../../widgets/app_widgets.dart';

/// Administrator login screen — separate from the mobile login flow.
///
/// Matches the admin-login design: a single centered card with a campus
/// banner at the top, email/password fields, and a teal "Sign in" button.
///
/// Authenticates against the same backend as the mobile app
/// (`POST /api/users/login` sets the httpOnly session cookies) but through
/// its own UI. Only accounts whose `users.role = 'admin'` may enter the
/// dashboard; everyone else is logged back out with an explanation.
///
/// The mobile login (`AuthScreen`) is not touched by this screen.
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
    // Already signed in as admin? Skip the form and open the dashboard.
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
        // Correct password, wrong portal: end the session and say so.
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

  Widget _banner(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(24),
      ),
      child: SizedBox(
        height: 150,
        width: double.infinity,
        child: Image.asset(
          'assets/images/login-campus.jpg',
          fit: BoxFit.cover,
          errorBuilder: (context, _, __) => Container(
            color: scheme.surfaceContainer,
            child: Icon(
              Icons.school_outlined,
              color: scheme.onSurfaceVariant,
              size: 48,
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Admin Portal',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _banner(context),
                  const SizedBox(height: 24),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Image.asset(
                      'assets/icons/borrowcircle_icon.jpeg',
                      fit: BoxFit.cover,
                      errorBuilder: (context, _, __) => Icon(
                        Icons.build_circle_outlined,
                        color: scheme.primary,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _pill(context),
                  const SizedBox(height: 24),
                  Text(
                    'Welcome back',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sign in to manage BorrowCircle.',
                    style: TextStyle(
                      fontSize: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: AppColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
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
                          suffixIcon: Icons.mail_outline,
                          keyboardType: TextInputType.emailAddress,
                          validator: Validators.email,
                        ),
                        const SizedBox(height: 20),
                        AppTextField(
                          controller: _password,
                          label: 'Password',
                          hint: 'Enter your password',
                          isPassword: true,
                          validator: Validators.password,
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {},
                            child: const Text(
                              'Forgot password?',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 56,
                          child: PrimaryButton(
                            text: 'Sign in',
                            isLoading: _loading,
                            onPressed: _loading ? null : _login,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Restricted access for BorrowCircle administrators.',
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'BorrowCircle Admin · Secure sign-in',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
