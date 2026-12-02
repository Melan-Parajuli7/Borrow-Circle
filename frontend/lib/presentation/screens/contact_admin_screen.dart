import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/conversation_viewmodel.dart';
import '../widgets/app_widgets.dart';

/// Screen for starting a conversation with the admin support team.
///
/// Opens from Profile → "Contact admin" menu. Calls
/// [ConversationViewModel.startAdminConversation] and navigates to
/// [ChatPage] on success.
class ContactAdminScreen extends StatefulWidget {
  const ContactAdminScreen({super.key});

  @override
  State<ContactAdminScreen> createState() => _ContactAdminScreenState();
}

class _ContactAdminScreenState extends State<ContactAdminScreen> {
  bool _starting = false;

  Future<void> _startChat() async {
    setState(() => _starting = true);
    try {
      final vm = context.read<ConversationViewModel>();
      final conversation = await vm.startAdminConversation();
      if (!mounted) return;
      if (conversation != null) {
        Navigator.pushNamed(context, '/chat', arguments: conversation);
      } else if (vm.error != null) {
        showSnack(context, vm.error!, isError: true);
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Contact Admin'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.support_agent_outlined,
                      size: 64,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Start a conversation with the BorrowCircle support team for help with:',
                      style: TextStyle(
                        fontSize: 17,
                        color: scheme.onSurface,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _HelpItem(
                      icon: Icons.account_circle_outlined,
                      text: 'Account issues',
                    ),
                    _HelpItem(
                      icon: Icons.gavel_outlined,
                      text: 'Loan disputes',
                    ),
                    _HelpItem(
                      icon: Icons.bug_report_outlined,
                      text: 'Technical problems',
                    ),
                    _HelpItem(
                      icon: Icons.lightbulb_outline,
                      text: 'Feature requests',
                    ),
                    const SizedBox(height: 32),
                    PrimaryButton(
                      text: 'Start Chat',
                      icon: Icons.chat_outlined,
                      isLoading: _starting,
                      onPressed: _starting ? null : _startChat,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HelpItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.primary, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 16, color: scheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
