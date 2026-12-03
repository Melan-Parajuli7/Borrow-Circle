import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';
import 'package:borrowcircle/presentation/routes/admin_routes.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';
import 'package:borrowcircle/presentation/widgets/admin/admin_gate.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.restoredUser);

  final UserModel? restoredUser;
  var restoreCalled = false;

  @override
  UserModel? get currentUser => null;
  @override
  String? get accessToken => null;
  @override
  String? get refreshToken => null;
  @override
  bool get isLoggedIn => false;
  @override
  Future<UserModel?> restoreSession() async {
    restoreCalled = true;
    return restoredUser;
  }

  @override
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async => throw UnimplementedError();
  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
  }) async => throw UnimplementedError();
  @override
  Future<UserModel> getMe() async => throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? avatarPath,
  }) async => throw UnimplementedError();
}

void main() {
  testWidgets('restores a saved admin session before guarding the page', (
    tester,
  ) async {
    final repository = _FakeAuthRepository(
      const UserModel(
        id: 8,
        fullName: 'Portal Admin',
        email: 'admin@example.com',
        role: 'admin',
      ),
    );
    final auth = AuthViewModel(repository);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          routes: {
            AdminRoutes.login: (_) => const Scaffold(body: Text('Admin login')),
          },
          home: const Scaffold(
            body: AdminGate(child: Text('Protected dashboard')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.restoreCalled, isTrue);
    expect(find.text('Protected dashboard'), findsOneWidget);
    expect(find.text('Admin login'), findsNothing);
  });
}
