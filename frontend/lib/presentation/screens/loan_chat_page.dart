import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/conversation_model.dart';
import '../../data/models/loan_model.dart';
import '../../data/services/chat_service.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/chat_viewmodel.dart';
import '../widgets/app_widgets.dart';
import '../widgets/chat_input_field.dart';
import '../widgets/message_bubble.dart';

/// The chat page for a single loan conversation.
///
/// Opened from a loan card ("Message") after
/// [ConversationViewModel.startLoanConversation]. It behaves exactly like
/// [ChatPage] but shows a loan context banner (item, period, your role) so
/// both parties always know which loan the thread belongs to.
class LoanChatPage extends StatefulWidget {
  /// Creates a [LoanChatPage] for the loan [conversation] about [loan].
  const LoanChatPage({
    super.key,
    required this.conversation,
    required this.loan,
  });

  /// Conversation returned when the loan chat was started.
  final ConversationModel conversation;

  /// The loan this conversation belongs to.
  final LoanModel loan;

  @override
  State<LoanChatPage> createState() => _LoanChatPageState();
}

class _LoanChatPageState extends State<LoanChatPage> {
  @override
  Widget build(BuildContext context) {
    final conversation = widget.conversation;
    final auth = context.read<AuthViewModel>();
    final currentUid = auth.user?.id.toString() ?? '';
    final partnerName = conversation.otherParticipantName(currentUid);
    final isOwner = widget.loan.ownerId == (auth.user?.id ?? -1);

    return ChangeNotifierProvider(
      create: (_) => ChatViewModel(
        chatService: context.read<ChatService>(),
        conversationId: conversation.id,
        currentUid: currentUid,
        otherUid: conversation.otherParticipantId(currentUid),
        otherName: partnerName,
      ),
      child: _LoanChatPageBody(
        conversation: conversation,
        partner: partnerName,
        contextNote: _loanNote(isOwner),
      ),
    );
  }

  /// One-line banner text describing the loan this chat belongs to.
  String _loanNote(bool isOwner) {
    final role = isOwner ? 'Lending' : 'Borrowing';
    return '${role}: ${widget.loan.itemTitle} '
        '(${widget.loan.startDate} – ${widget.loan.endDate})';
  }
}

class _LoanChatPageBody extends StatefulWidget {
  /// Creates a [_LoanChatPageBody] showing [conversation] with [partner].
  const _LoanChatPageBody({
    required this.conversation,
    required this.partner,
    required this.contextNote,
  });

  final ConversationModel conversation;
  final String partner;
  final String contextNote;

  @override
  State<_LoanChatPageBody> createState() => _LoanChatPageBodyState();
}

class _LoanChatPageBodyState extends State<_LoanChatPageBody> {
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
            _LoanContextBanner(note: widget.contextNote),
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
            ChatInputField(onSend: context.read<ChatViewModel>().sendMessage),
          ],
        ),
      ),
    );
  }
}

/// Teal banner naming the loan (and its period) this thread belongs to.
class _LoanContextBanner extends StatelessWidget {
  const _LoanContextBanner({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.repeat, size: 18, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              note,
              style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
