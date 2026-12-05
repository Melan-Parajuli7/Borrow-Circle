import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../../data/models/community_models.dart';
import '../utils/format.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/community_viewmodel.dart';
import '../widgets/app_widgets.dart';
import './add_item_screen.dart';
import './owner_profile_screen.dart';

/// Campus "Wanted" board: students post items they need and owners can reply
/// or list a matching item.
class WantedBoardScreen extends StatefulWidget {
  const WantedBoardScreen({super.key});

  @override
  State<WantedBoardScreen> createState() => _WantedBoardScreenState();
}

class _WantedBoardScreenState extends State<WantedBoardScreen> {
  String? _category;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CommunityViewModel>().loadWanted();
    });
  }

  Future<void> _openCreateSheet() async {
    final title = TextEditingController();
    final notes = TextEditingController();
    String? cat = AppStatic.categories.first;
    final from = TextEditingController();
    final to = TextEditingController();

    Future<void> pick(TextEditingController c, VoidCallback refresh) async {
      final d = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 1)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 60)),
      );
      if (d != null) {
        c.text = Fmt.toApi(d);
        refresh();
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Request an item you need',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: title,
                    label: 'Item needed',
                    hint: 'e.g., Casio fx-991EX calculator or Arduino Uno',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Category',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in AppStatic.categories)
                        ChoiceChip(
                          label: Text(c),
                          selected: cat == c,
                          onSelected: (_) => setSheet(() => cat = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: from,
                          label: 'From',
                          hint: 'Optional',
                          readOnly: true,
                          suffixIcon: Icons.calendar_today,
                          onTap: () => pick(from, () => setSheet(() {})),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppTextField(
                          controller: to,
                          label: 'To',
                          hint: 'Optional',
                          readOnly: true,
                          suffixIcon: Icons.calendar_today,
                          onTap: () => pick(to, () => setSheet(() {})),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: notes,
                    label: 'Notes (optional)',
                    hint: 'Need it for Monday practical exam',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    text: 'Post to Wanted Board',
                    icon: Icons.campaign_outlined,
                    onPressed: () async {
                      if (title.text.trim().isEmpty) {
                        showSnack(ctx, 'Please enter an item title', isError: true);
                        return;
                      }
                      final vm = context.read<CommunityViewModel>();
                      final ok = await vm.postWanted(
                        title: title.text,
                        category: cat,
                        notes: notes.text,
                        neededFrom: from.text,
                        neededTo: to.text,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        showSnack(
                          context,
                          ok
                              ? 'Posted to Campus Wanted Board.'
                              : (vm.error ?? 'Failed to post'),
                          isError: !ok,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vm = context.watch<CommunityViewModel>();
    final meId = context.watch<AuthViewModel>().user?.id;
    final filtered = _category == null
        ? vm.wanted
        : vm.wanted
              .where(
                (w) =>
                    (w.category ?? '').toLowerCase() ==
                    _category!.toLowerCase(),
              )
              .toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateSheet,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Post request'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Wanted board'),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: _category == null,
                      onSelected: (_) => setState(() => _category = null),
                    ),
                  ),
                  for (final c in AppStatic.categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: _category == c,
                        onSelected: (v) =>
                            setState(() => _category = v ? c : null),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: vm.isLoading && vm.wanted.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : vm.error != null && vm.wanted.isEmpty
                  ? ErrorState(
                      message: vm.error!,
                      onRetry: () => vm.loadWanted(),
                    )
                  : filtered.isEmpty
                  ? EmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'Nothing posted yet',
                      message:
                          'Students can post equipment or textbooks they need for projects or exams.',
                      action: SizedBox(
                        width: 190,
                        child: ElevatedButton(
                          onPressed: _openCreateSheet,
                          child: const Text('Post what you need'),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => vm.loadWanted(),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => _WantedCard(
                          item: filtered[i],
                          isMine: filtered[i].requesterId == meId,
                          onFulfill: () => vm.closeWanted(filtered[i].id),
                          onOffer: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AddItemScreen(),
                            ),
                          ),
                          onOpenUser: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => OwnerProfileScreen(
                                ownerId: filtered[i].requesterId,
                                ownerName: filtered[i].requesterName,
                                ownerAvatar: filtered[i].requesterAvatar,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WantedCard extends StatelessWidget {
  final WantedRequestModel item;
  final bool isMine;
  final VoidCallback onFulfill;
  final VoidCallback onOffer;
  final VoidCallback onOpenUser;

  const _WantedCard({
    required this.item,
    required this.isMine,
    required this.onFulfill,
    required this.onOffer,
    required this.onOpenUser,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PillTag(text: item.category ?? 'General', icon: Icons.tag),
              const Spacer(),
              if (item.neededFrom != null && item.neededTo != null)
                Text(
                  Fmt.range(item.neededFrom!, item.neededTo!),
                  style: TextStyle(fontSize: 12, color: scheme.primary),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          if (item.notes != null && item.notes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.notes!,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onOpenUser,
                  child: Row(
                    children: [
                      UserAvatar(
                        name: item.requesterName,
                        avatar: item.requesterAvatar,
                        radius: 14,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          item.requesterName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (item.isVerified) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.verified, size: 15, color: scheme.primary),
                      ],
                    ],
                  ),
                ),
              ),
              if (isMine)
                TextButton(
                  onPressed: onFulfill,
                  child: const Text('Mark fulfilled'),
                )
              else
                OutlinedButton(
                  onPressed: onOffer,
                  child: const Text('I have this'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
