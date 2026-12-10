// Notifications must belong to exactly one account. These tests cover the
// regression where every user on a device shared one persisted inbox.
//
// Run with:  flutter test test/notification_isolation_test.dart

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/data/models/notification_model.dart';
import 'package:borrowcircle/data/repositories/notification_repository_impl.dart';
import 'package:borrowcircle/presentation/viewmodels/notification_viewmodel.dart';

NotificationModel _notification(String id, {bool isRead = false}) =>
    NotificationModel(
      id: id,
      title: 'Title $id',
      message: 'Message $id',
      isRead: isRead,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('each account has its own persisted inbox', () async {
    final repository = NotificationRepositoryImpl();

    await repository.save(1, [_notification('for-user-1')]);
    await repository.save(2, [_notification('for-user-2')]);

    expect(
      (await repository.load(1)).map((n) => n.id),
      ['for-user-1'],
    );
    expect(
      (await repository.load(2)).map((n) => n.id),
      ['for-user-2'],
    );
    expect(await repository.load(3), isEmpty);
  });

  test('the old shared inbox is discarded instead of leaking', () async {
    SharedPreferences.setMockInitialValues({
      'borrowcircle_notifications': [
        jsonEncode(_notification('from-another-account').toJson()),
      ],
    });

    final repository = NotificationRepositoryImpl();
    expect(await repository.load(9), isEmpty);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('borrowcircle_notifications'), isNull);
  });

  test('switching accounts replaces the in-memory inbox', () async {
    final repository = NotificationRepositoryImpl();
    await repository.save(1, [_notification('one')]);
    await repository.save(2, [_notification('two')]);

    final viewModel = NotificationViewModel(repository);
    await viewModel.load(1);
    expect(viewModel.notifications.map((n) => n.id), ['one']);

    await viewModel.load(2);
    expect(viewModel.notifications.map((n) => n.id), ['two']);
  });

  test('reset clears the inbox and the owner before logout', () async {
    final repository = NotificationRepositoryImpl();
    await repository.save(1, [_notification('one')]);

    final viewModel = NotificationViewModel(repository);
    await viewModel.load(1);
    expect(viewModel.userId, 1);

    viewModel.reset();
    expect(viewModel.notifications, isEmpty);
    expect(viewModel.userId, isNull);
  });

  test('marking one notification read persists only for its owner', () async {
    final repository = NotificationRepositoryImpl();
    await repository.save(1, [_notification('one')]);
    await repository.save(2, [_notification('two')]);

    final viewModel = NotificationViewModel(repository);
    await viewModel.load(1);
    await viewModel.markRead('one');

    expect(viewModel.notifications.single.isRead, isTrue);
    expect((await repository.load(1)).single.isRead, isTrue);
    expect((await repository.load(2)).single.isRead, isFalse);
  });

  test('mark all read marks every notification and persists', () async {
    final repository = NotificationRepositoryImpl();
    await repository.save(1, [_notification('a'), _notification('b')]);

    final viewModel = NotificationViewModel(repository);
    await viewModel.load(1);
    await viewModel.markAllRead();

    expect(viewModel.unreadCount, 0);
    expect((await repository.load(1)).every((n) => n.isRead), isTrue);
  });

  test('generated notifications are ignored while signed out', () async {
    final repository = NotificationRepositoryImpl();
    final viewModel = NotificationViewModel(repository);

    await viewModel.mergeGenerated([_notification('orphan')]);

    expect(viewModel.notifications, isEmpty);
    expect(await repository.load(1), isEmpty);
  });
}
