import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:borrowcircle/data/models/conversation_model.dart';
import 'package:borrowcircle/presentation/widgets/conversation_tile.dart';

void main() {
  ConversationModel buildConversation({
    int unreadCount = 0,
    String? lastMessage,
  }) {
    return ConversationModel(
      id: 1,
      participantId: 7,
      participantName: 'Rin Okafor',
      lastMessage: lastMessage,
      unreadCount: unreadCount,
    );
  }

  testWidgets('shows partner name and last message preview', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationTile(
            conversation: buildConversation(lastMessage: 'Pickup at 3?'),
            currentUid: '4',
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Rin Okafor'), findsOneWidget);
    expect(find.text('Pickup at 3?'), findsOneWidget);
  });

  testWidgets('shows unread badge only when there are unread messages',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationTile(
            conversation: buildConversation(unreadCount: 0),
            currentUid: '4',
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('0'), findsNothing);
    expect(find.text('99+'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationTile(
            conversation: buildConversation(unreadCount: 3),
            currentUid: '4',
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('caps large unread counts at 99+', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationTile(
            conversation: buildConversation(unreadCount: 150),
            currentUid: '4',
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('fires onTap when tapped', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationTile(
            conversation: buildConversation(),
            currentUid: '4',
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Rin Okafor'));
    expect(tapped, isTrue);
  });
}