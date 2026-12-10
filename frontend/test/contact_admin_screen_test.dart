import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/core/network/api_client.dart';
import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/models/conversation_model.dart';
import 'package:borrowcircle/data/models/message_model.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';
import 'package:borrowcircle/data/services/chat_service.dart';
import 'package:borrowcircle/presentation/screens/contact_admin_screen.dart';
import 'package:borrowcircle/presentation/screens/chat_page.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';
import 'package:borrowcircle/presentation/viewmodels/conversation_viewmodel.dart';

/// Auth repository stub that already has a logged-in user.
class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._user);

  final UserModel _user;

  @override
  UserModel? get currentUser => _user;

  @override
  Future<UserModel?> restoreSession() async => _user;

  @override
  bool get isLoggedIn => true;

  @override
  String? get accessToken => 'test-token';

  @override
  String? get refreshToken => 'test-refresh';

  @override
  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<UserModel> getMe() async => _user;

  @override
  Future<void> logout() async {}

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? avatarPath,
  }) async =>
      _user;
}

/// ChatService stub: starting the admin chat returns a fixed conversation.
class _FakeChatService extends ChatService {
  _FakeChatService(SharedPreferences prefs)
      : super(ApiClient(http.Client(), prefs));

  int adminChatStarts = 0;
  Object? startError;

  @override
  Future<ConversationModel> startAdminConversation() async {
    adminChatStarts++;
    if (startError != null) throw startError!;
    return const ConversationModel(
      id: 42,
      participantId: 1,
      participantName: 'BorrowCircle Support',
    );
  }

  @override
  Future<List<ConversationModel>> conversations({
    int page = 1,
    int limit = 50,
  }) async =>
      const [
        ConversationModel(
          id: 42,
          participantId: 1,
          participantName: 'BorrowCircle Support',
        ),
      ];

  @override
  Future<List<MessageModel>> messages(
    int conversationId, {
    int page = 1,
    int limit = 50,
  }) async =>
      const [];

  @override
  Future<void> markRead(int conversationId) async {}

  @override
  Future<MessageModel> sendMessage(int conversationId, String text) async =>
      MessageModel(
        id: 1,
        conversationId: conversationId,
        senderId: 4,
        text: text,
        sentAt: DateTime(2026, 11, 27),
      );
}

void main() {
  final me = const UserModel(
    id: 4,
    fullName: 'Sam Doe',
    email: 'sam@campus.edu',
  );

  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('renders the help topics and the start button', (tester) async {
    final auth = AuthViewModel(_FakeAuthRepository(me));
    await auth.tryAutoLogin();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          Provider<ChatService>(create: (_) => _FakeChatService(prefs)),
          ChangeNotifierProvider(
            create: (context) =>
                ConversationViewModel(context.read<ChatService>()),
          ),
        ],
        child: const MaterialApp(home: ContactAdminScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Contact Admin'), findsOneWidget);
    expect(find.text('Account issues'), findsOneWidget);
    expect(find.text('Loan disputes'), findsOneWidget);
    expect(find.text('Technical problems'), findsOneWidget);
    expect(find.text('Feature requests'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Start Chat'), findsOneWidget);
  });

  testWidgets('starts the conversation and navigates to the chat page',
      (tester) async {
    final auth = AuthViewModel(_FakeAuthRepository(me));
    await auth.tryAutoLogin();
    final chatService = _FakeChatService(prefs);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          Provider<ChatService>.value(value: chatService),
          ChangeNotifierProvider(
            create: (context) =>
                ConversationViewModel(context.read<ChatService>()),
          ),
        ],
        child: MaterialApp(
          onGenerateRoute: (settings) => MaterialPageRoute(
            builder: (_) {
              if (settings.name == '/chat') {
                return ChatPage(conversation: settings.arguments is ConversationModel
                    ? settings.arguments as ConversationModel
                    : const ConversationModel(
                        id: 0,
                        participantId: 1,
                        participantName: '?',
                      ));
              }
              return const ContactAdminScreen();
            },
          ),
          home: const ContactAdminScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Start Chat'));
    await tester.pumpAndSettle();

    expect(chatService.adminChatStarts, 1);
    // The new support conversation is now open in the chat page.
    expect(find.byType(ChatPage), findsOneWidget);
    expect(
      find.text('Is the drill still free on Saturday?'),
      findsNothing,
    );
  });

  testWidgets('shows an error snackbar when starting fails', (tester) async {
    final auth = AuthViewModel(_FakeAuthRepository(me));
    await auth.tryAutoLogin();
    final chatService = _FakeChatService(prefs)
      ..startError = Exception('boom');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          Provider<ChatService>.value(value: chatService),
          ChangeNotifierProvider(
            create: (context) =>
                ConversationViewModel(context.read<ChatService>()),
          ),
        ],
        child: const MaterialApp(home: ContactAdminScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Start Chat'));
    await tester.pumpAndSettle();

    expect(chatService.adminChatStarts, 1);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(ContactAdminScreen), findsOneWidget);
  });
}