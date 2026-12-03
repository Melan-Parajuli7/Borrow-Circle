import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/viewmodels/auth_viewmodel.dart';
import '../../utils/validators.dart';
import '../../widgets/app_widgets.dart';

/// Administrator login screen — separate from the mobile login flow.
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
  bool _showPassword = false;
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

  bool _isNarrow(BuildContext context) =>
      MediaQuery.of(context).size.width < 768;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final narrow = _isNarrow(context);

    final branding = Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 40),
          Container(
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
                  'BorrowCircle · Campus Marketplace',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
          Image.asset(
            'assets/images/login-campus.jpg',
            height: 220,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (context, _, __) => Container(
              height: 220,
              color: scheme.surfaceContainer,
              child: Icon(
                Icons.school_outlined,
                color: scheme.onSurfaceVariant,
                size: 72,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Borrow. Lend. Connect.',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'The student marketplace for sharing what you own with the people '
            'around you.',
            style: TextStyle(
              fontSize: 15,
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 30),
          Row(
            children: List.generate(3, (i) => Container(
              margin: const EdgeInsets.only(right: 6),
              width: i == 0 ? 14 : 10,
              height: i == 0 ? 14 : 10,
              decoration: BoxDecoration(
                color: i == 0 ? AppColors.primary : scheme.outlineVariant,
                shape: BoxShape.circle,
              ),
            )),
          ),
        ],
      ),
    );

    final form = Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(
            'assets/icons/borrowcircle_icon.jpeg',
            width: 36,
            height: 36,
            errorBuilder: (context, _, __) => Icon(
              Icons.build_circle_outlined,
              color: scheme.primary,
              size: 36,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'BorrowCircle',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 20,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Administrator portal',
            style: TextStyle(
              fontSize: 14,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 26),
          Text(
            'Welcome back',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sign in with your administrator account to continue.',
            style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: AppColors.error, size: 18),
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
              children: [
                AppTextField(
                  controller: _email,
                  label: 'Email',
                  hint: 'admin@college.edu',
                  suffixIcon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  validator: Validators.email,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _password,
                  label: 'Password',
                  hint: '••••••••',
                  isPassword: !_showPassword,
                  validator: Validators.password,
                  suffixIcon: _showPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  onTap: () => setState(() => _showPassword = !_showPassword),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: PrimaryButton(
                    text: 'Sign in',
                    icon: Icons.arrow_forward,
                    isLoading: _loading,
                    onPressed: _loading ? null : _login,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Restricted area · BorrowCircle v1.0',
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: narrow
            ? Column(
                children: [
                  Expanded(child: branding),
                  const SizedBox(height: 16),
                  Expanded(child: SingleChildScrollView(child: form)),
                ],
              )
            : Row(
                children: [
                  Expanded(flex: 5, child: branding),
                  Expanded(flex: 5, child: form),
                ],
              ),
      ),
    );
  }
}
