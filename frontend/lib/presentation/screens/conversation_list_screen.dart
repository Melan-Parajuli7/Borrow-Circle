import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../routes/app_routes.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/conversation_viewmodel.dart';
import '../widgets/app_widgets.dart';
import '../widgets/conversation_tile.dart';

/// The conversation list: the user's existing chats.
///
/// Tapping a conversation opens the chat page. New chats are started from a
/// loan or the Contact admin entry in the profile.
///
/// Observes [ConversationViewModel] and never calls the API directly.
class ConversationListPage extends StatefulWidget {
  /// Creates a [ConversationListPage] with an optional [key].
  const ConversationListPage({super.key});

  @override
  State<ConversationListPage> createState() => _ConversationListPageState();
}

class _ConversationListPageState extends State<ConversationListPage> {
  bool _loaded = false;

  /// Loads the conversation list once the user id is known.
  ///
  /// Deferred to a post-frame callback so the first `load()` cannot notify
  /// listeners in the middle of a build.
  void _loadOnce(String meId) {
    if (_loaded || meId.isEmpty || !mounted) return;
    _loaded = true;
    context.read<ConversationViewModel>().load(meId);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final meId = auth.user?.id.toString() ?? '';
    if (!_loaded && meId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadOnce(meId));
    }
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(ScreenHeader.appBarHeight(context)),
        child: const ScreenHeader(title: 'Messages', reserveStatusBar: true),
      ),
      body: Consumer<ConversationViewModel>(
        builder: (context, vm, child) {
          if (vm.isLoading && vm.conversations.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (vm.error != null && vm.conversations.isEmpty) {
            return ErrorState(message: vm.error!, onRetry: () => vm.refresh());
          }
          if (vm.conversations.isEmpty) {
            final scheme = Theme.of(context).colorScheme;
            return RefreshIndicator(
              onRefresh: vm.refresh,
              color: scheme.primary,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: EmptyState(
                      icon: Icons.chat_bubble_outline,
                      title: 'No conversations yet',
                      message:
                          'Message a lender or borrower from a loan, or contact '
                          'an admin from your profile.',
                      action: SizedBox(
                        width: 200,
                        child: PrimaryButton(
                          text: 'Contact Admin',
                          icon: Icons.support_agent_outlined,
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.contactAdmin,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: vm.refresh,
            color: scheme.primary,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: vm.conversations.length,
              itemBuilder: (context, i) => ConversationTile(
                conversation: vm.conversations[i],
                currentUid: meId,
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.chat,
                  arguments: vm.conversations[i],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
