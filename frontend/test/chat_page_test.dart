import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:borrowcircle/core/network/api_client.dart';
import 'package:borrowcircle/core/network/app_exception.dart';
import 'package:borrowcircle/data/models/conversation_model.dart';
import 'package:borrowcircle/data/models/auth_response.dart';
import 'package:borrowcircle/data/models/message_model.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/data/repositories/auth_repository.dart';
import 'package:borrowcircle/data/services/chat_service.dart';
import 'package:borrowcircle/presentation/screens/chat_page.dart';
import 'package:borrowcircle/presentation/viewmodels/auth_viewmodel.dart';
import 'package:borrowcircle/presentation/widgets/app_widgets.dart';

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

/// ChatService stub with in-memory messages, no network.
class _FakeChatService extends ChatService {
  _FakeChatService(SharedPreferences prefs)
      : super(ApiClient(http.Client(), prefs));

  List<MessageModel> chatMessages = List.of(defaultMessages);
  int? markedReadConversationId;
  int? lastSentToConversation;
  Object? loadError;
  Object? sendError;

  @override
  Future<List<MessageModel>> messages(
    int conversationId, {
    int page = 1,
    int limit = 50,
  }) async {
    if (loadError != null) throw loadError!;
    return chatMessages;
  }

  @override
  Future<void> markRead(int conversationId) async {
    markedReadConversationId = conversationId;
  }

  @override
  Future<MessageModel> sendMessage(int conversationId, String text) async {
    if (sendError != null) throw sendError!;
    lastSentToConversation = conversationId;
    final message = MessageModel(
      id: chatMessages.length + 1,
      conversationId: conversationId,
      senderId: 4,
      text: text,
      sentAt: DateTime.now(),
    );
    chatMessages.add(message);
    return message;
  }
}

final List<MessageModel> defaultMessages = [
  MessageModel(
    id: 1,
    conversationId: 1,
    senderId: 7,
    senderName: 'Rin Okafor',
    text: 'Is the drill still free on Saturday?',
    sentAt: DateTime(2026, 11, 27, 9, 30),
  ),
  MessageModel(
    id: 2,
    conversationId: 1,
    senderId: 4,
    text: 'Yes, pickup after 10am.',
    sentAt: DateTime(2026, 11, 27, 9, 32),
  ),
];

void main() {
  final conversation = const ConversationModel(
    id: 1,
    participantId: 7,
    participantName: 'Rin Okafor',
    itemTitle: 'Cordless drill',
  );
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

  Widget wrap(Widget child, ChatService chatService, AuthViewModel auth) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        Provider<ChatService>.value(value: chatService),
      ],
      child: MaterialApp(home: child),
    );
  }

  Future<AuthViewModel> loggedInAuth() async {
    final authViewModel = AuthViewModel(_FakeAuthRepository(me));
    await authViewModel.tryAutoLogin();
    return authViewModel;
  }

  testWidgets('renders both sides of the conversation', (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs);

    await tester.pumpWidget(
      wrap(ChatPage(conversation: conversation), chatService, auth),
    );
    await tester.pumpAndSettle();

    expect(find.text('Is the drill still free on Saturday?'), findsOneWidget);
    expect(find.text('Yes, pickup after 10am.'), findsOneWidget);
    // Partner name appears in the app bar.
    expect(find.text('Rin Okafor'), findsWidgets);
  });

  testWidgets('marks the conversation read after loading', (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs);

    await tester.pumpWidget(
      wrap(ChatPage(conversation: conversation), chatService, auth),
    );
    await tester.pumpAndSettle();

    expect(chatService.markedReadConversationId, 1);
  });

  testWidgets('sends a typed message through the input field', (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs);

    await tester.pumpWidget(
      wrap(ChatPage(conversation: conversation), chatService, auth),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Friday works too');
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    expect(chatService.lastSentToConversation, 1);
    expect(find.text('Friday works too'), findsOneWidget);
  });

  testWidgets('shows the context note when one is passed', (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs);

    await tester.pumpWidget(
      wrap(
        ChatPage(conversation: conversation, contextNote: 'Loan: Cordless drill'),
        chatService,
        auth,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Loan: Cordless drill'), findsOneWidget);
  });

  testWidgets('shows the empty state until the first message arrives',
      (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs)..chatMessages = [];

    await tester.pumpWidget(
      wrap(ChatPage(conversation: conversation), chatService, auth),
    );
    await tester.pumpAndSettle();

    expect(find.text('No messages yet'), findsOneWidget);
    expect(
      find.text('Send a message to start the conversation.'),
      findsOneWidget,
    );
  });

  testWidgets('shows friendly ErrorState instead of raw AppException when loading fails',
      (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs)
      ..loadError = BadRequestException('Could not load chat history', 500);

    await tester.pumpWidget(
      wrap(ChatPage(conversation: conversation), chatService, auth),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text('Could not load chat history'), findsOneWidget);
    expect(find.textContaining('AppException:'), findsNothing);
  });

  testWidgets('shows ErrorBanner message box when sending fails with existing messages',
      (tester) async {
    final auth = await loggedInAuth();
    final chatService = _FakeChatService(prefs)
      ..sendError = BadRequestException('Chat is closed for this loan', 403);

    await tester.pumpWidget(
      wrap(ChatPage(conversation: conversation), chatService, auth),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hello?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorBanner), findsOneWidget);
    expect(find.text('Chat is closed for this loan'), findsOneWidget);
    expect(find.textContaining('AppException:'), findsNothing);
  });
}
