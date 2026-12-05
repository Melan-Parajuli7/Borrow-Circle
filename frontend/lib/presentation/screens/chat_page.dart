import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/conversation_model.dart';
import '../../data/services/chat_service.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/chat_viewmodel.dart';
import '../widgets/app_widgets.dart';
import '../widgets/chat_input_field.dart';
import '../widgets/message_bubble.dart';

/// The chat page for one conversation: message list + input field.
///
/// The route argument is the [ConversationModel]. The page scopes a
/// [ChatViewModel] to this conversation and never calls the API directly.
class ChatPage extends StatefulWidget {
  /// Creates a [ChatPage] with an optional [key].
  const ChatPage({super.key, this.conversation, this.contextNote});

  /// Conversation passed directly when opened from a loan card.
  final ConversationModel? conversation;

  /// Optional context banner for purpose-specific chat pages.
  final String? contextNote;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  @override
  Widget build(BuildContext context) {
    final conversation =
        widget.conversation ??
        ModalRoute.of(context)!.settings.arguments as ConversationModel;
    final auth = context.read<AuthViewModel>();
    final currentUid = auth.user?.id.toString() ?? '';
    final partnerName = conversation.otherParticipantName(currentUid);

    return ChangeNotifierProvider(
      create: (_) => ChatViewModel(
        chatService: context.read<ChatService>(),
        conversationId: conversation.id,
        currentUid: currentUid,
        otherUid: conversation.otherParticipantId(currentUid),
        otherName: conversation.otherParticipantName(currentUid),
      ),
      child: _ChatPageBody(
        conversation: conversation,
        partner: partnerName,
        contextNote: widget.contextNote,
      ),
    );
  }
}

class _ChatPageBody extends StatefulWidget {
  /// Creates a [_ChatPageBody] showing [conversation] with [partner] name.
  const _ChatPageBody({
    required this.conversation,
    required this.partner,
    this.contextNote,
  });

  final ConversationModel conversation;
  final String partner;
  final String? contextNote;

  @override
  State<_ChatPageBody> createState() => _ChatPageBodyState();
}

class _ChatPageBodyState extends State<_ChatPageBody> {
  final _scroll = ScrollController();
  var _renderedMessageCount = -1;

  @override
  void initState() {
    super.initState();
    // Deferred so the first `load()` cannot notify listeners mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChatViewModel>().load();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollBottom() {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _onRefresh() async {
    await context.read<ChatViewModel>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vm = context.watch<ChatViewModel>();
    final meId = context.read<AuthViewModel>().user?.id.toString() ?? '';

    if (_renderedMessageCount != vm.messages.length && vm.messages.isNotEmpty) {
      _renderedMessageCount = vm.messages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollBottom());
    }

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(ScreenHeader.appBarHeight(context)),
        child: ScreenHeader(title: widget.partner, reserveStatusBar: true),
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        color: scheme.primary,
        child: Column(
          children: [
            if (widget.contextNote != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.contextNote!,
                  style: TextStyle(color: scheme.onSurface, fontSize: 13),
                ),
              ),
            Expanded(
              child: vm.isLoading && vm.messages.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : vm.error != null && vm.messages.isEmpty
                  ? ErrorState(
                      message: vm.error!,
                      onRetry: () => vm.load(),
                    )
                  : vm.messages.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.6,
                          child: const EmptyState(
                            icon: Icons.chat_bubble_outline,
                            title: 'No messages yet',
                            message:
                                'Send a message to start the conversation.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      reverse: false,
                      itemCount: vm.messages.length,
                      itemBuilder: (context, i) => MessageBubble(
                        message: vm.messages[i],
                        isMine: vm.messages[i].isSentBy(meId),
                      ),
                    ),
            ),
            if (vm.error != null && vm.messages.isNotEmpty)
              ErrorBanner(
                message: vm.error!,
                onRetry: () => vm.refresh(),
                onDismiss: () => vm.clearError(),
              ),
            if (widget.conversation.isAdminChat || widget.conversation.canSend)
              ChatInputField(onSend: context.read<ChatViewModel>().sendMessage)
            else
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: InfoBanner(
                  icon: Icons.lock_outline,
                  text:
                      'Chat is only available during an active borrow request or loan.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
