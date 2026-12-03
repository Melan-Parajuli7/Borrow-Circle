import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/viewmodels/auth_viewmodel.dart';
import '../../utils/validators.dart';
import '../../widgets/app_widgets.dart';

/// Administrator login screen matching the mobile login UI without Sign up.
///
/// Authenticates against the same backend as the mobile app
/// (`POST /api/users/login` sets the httpOnly session cookies). Only accounts
/// whose `users.role = 'admin'` may enter the dashboard; everyone else is
/// logged back out with an explanation.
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Admin portal', showBack: false),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppLogo(size: 60),
                        const SizedBox(height: 14),
                        Text(
                          'Good to see you.',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Log in to manage BorrowCircle as an administrator.',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 22),
                        if (_error != null) ...[
                          InfoBanner(
                            icon: Icons.error_outline_rounded,
                            text: _error!,
                            bg: scheme.errorContainer,
                            fg: scheme.error,
                          ),
                          const SizedBox(height: 18),
                        ],
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              AppTextField(
                                controller: _email,
                                label: 'University email',
                                hint: 'you@study.beds.ac.uk',
                                suffixIcon: Icons.mail_outline,
                                keyboardType: TextInputType.emailAddress,
                                validator: Validators.email,
                              ),
                              const SizedBox(height: 16),
                              AppTextField(
                                controller: _password,
                                label: 'Password',
                                hint: 'Your password',
                                isPassword: true,
                                validator: Validators.password,
                              ),
                              const SizedBox(height: 22),
                              PrimaryButton(
                                text: 'Log in',
                                icon: Icons.arrow_forward,
                                isLoading: _loading,
                                onPressed: _loading ? null : _login,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        const InfoBanner(
                          icon: Icons.admin_panel_settings_outlined,
                          text:
                              'Only BorrowCircle administrator accounts can access the admin portal.',
                        ),
                        const SizedBox(height: 18),
                        Center(
                          child: Text(
                            'By continuing, you agree to our Terms of Service\nand Privacy Policy.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
