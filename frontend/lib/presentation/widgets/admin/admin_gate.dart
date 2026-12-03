import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../routes/admin_routes.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Lets a route through only when the viewer is an admin.
///
/// The admin dashboard reuses the same account/auth backend as the mobile
/// app: admins are ordinary `users` rows with `role = 'admin'`. When the
/// session is missing or the role is not `'admin'` the viewer is sent to the
/// admin login screen on the next frame. The child still builds so there is
/// no frame where the route throws while the redirect is scheduled.
class AdminGate extends StatefulWidget {
  /// The page content, rendered when the viewer is an admin.
  final Widget child;

  const AdminGate({super.key, required this.child});

  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  bool _started = false;
  bool _checking = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final auth = context.read<AuthViewModel>();
    if (auth.isLoggedIn) {
      _checking = false;
      if (auth.user?.role != 'admin') _redirectToLogin();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSession());
  }

  Future<void> _restoreSession() async {
    final auth = context.read<AuthViewModel>();
    await auth.tryAutoLogin();
    if (!mounted) return;
    setState(() => _checking = false);
    if (!auth.isLoggedIn || auth.user?.role != 'admin') _redirectToLogin();
  }

  void _redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AdminRoutes.login, (route) => false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checking) return widget.child;
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
