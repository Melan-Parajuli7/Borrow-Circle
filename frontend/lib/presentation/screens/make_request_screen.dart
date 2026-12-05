import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../../data/models/group_model.dart';
import '../../data/models/item_model.dart';
import '../utils/format.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/group_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import '../widgets/app_widgets.dart';
import './choose_group_screen.dart';

/// Screen for creating a borrow request for an item (Step 1 of 2 when
/// choosing Peer-to-Group).
class MakeRequestScreen extends StatefulWidget {
  /// The item being requested.
  final ItemModel item;

  /// Optional matching group-owned items loaded on [ItemDetailsScreen].
  final List<ItemModel> groupAlternatives;

  /// Whether to preselect Peer-to-Group mode.
  final bool startAsGroup;

  const MakeRequestScreen({
    super.key,
    required this.item,
    this.groupAlternatives = const [],
    this.startAsGroup = false,
  });

  @override
  State<MakeRequestScreen> createState() => _MakeRequestScreenState();
}

class _MakeRequestScreenState extends State<MakeRequestScreen> {
  final _formKey = GlobalKey<FormState>();

  final _startDate = TextEditingController();
  final _endDate = TextEditingController();
  final _message = TextEditingController();

  late bool _borrowFromGroup = widget.item.isGroupItem || widget.startAsGroup;

  @override
  void dispose() {
    _startDate.dispose();
    _endDate.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(
        const Duration(days: AppStatic.maxBorrowDays),
      ),
    );
    if (date != null && mounted) {
      // Rebuild so the cost estimate reacts to the new date straight away.
      setState(() => controller.text = Fmt.toApi(date));
    }
  }

  /// The cost breakdown for the picked dates, or null while they are missing
  /// or the end date still sits before the start date.
  PricingEstimate? _estimate() {
    final start = Fmt.parseDay(_startDate.text);
    final end = Fmt.parseDay(_endDate.text);
    if (start == null || end == null || end.isBefore(start)) return null;
    final days = end.difference(start).inDays + 1;
    return widget.item.estimateCharges(days);
  }

  List<GroupModel> _resolveCandidateGroups(GroupViewModel groupVm, int myId) {
    final titleLower = widget.item.title.trim().toLowerCase();
    final exactItems = <ItemModel>[
      if (widget.item.isGroupItem) widget.item,
      ...widget.groupAlternatives,
      ...groupVm.groups
          .expand((g) => g.items)
          .where((i) => i.title.trim().toLowerCase() == titleLower),
    ];

    final dedup = <int, ItemModel>{
      for (final i in exactItems)
        if (i.ownerId != myId) i.id: i,
    };
    final exactGroups = GroupModel.fromItems(dedup.values.toList());
    if (exactGroups.isNotEmpty) return exactGroups;

    return groupVm.groups
        .where((g) => g.items.any((i) => i.ownerId != myId))
        .toList();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final groupVm = context.read<GroupViewModel>();
    final myId = context.read<AuthViewModel>().user?.id ?? 0;

    if (_borrowFromGroup) {
      final titleLower = widget.item.title.trim().toLowerCase();
      final exactGroups = GroupModel.fromItems([
        if (widget.item.isGroupItem) widget.item,
        ...widget.groupAlternatives,
        ...groupVm.groups
            .expand((g) => g.items)
            .where(
              (i) =>
                  i.ownerId != myId &&
                  i.title.trim().toLowerCase() == titleLower,
            ),
      ]);
      final candidateGroups = _resolveCandidateGroups(groupVm, myId);
      if (candidateGroups.isNotEmpty) {
        final chosenGroupName = await Navigator.push<String>(
          context,
          MaterialPageRoute(
            builder: (_) => ChooseGroupScreen(
              item: widget.item,
              startDate: _startDate.text,
              endDate: _endDate.text,
              message: _message.text.isEmpty ? null : _message.text,
              groups: candidateGroups,
              hasExactMatches: exactGroups.isNotEmpty,
            ),
          ),
        );
        if (!mounted) return;
        if (chosenGroupName != null) {
          Navigator.pop(context);
          showSnack(context, 'Group request sent to $chosenGroupName!');
        }
        return;
      }
    }

    final requestViewModel = context.read<RequestViewModel>();
    final ok = await requestViewModel.createRequest(
      itemId: widget.item.id,
      startDate: _startDate.text,
      endDate: _endDate.text,
      message: _message.text.isEmpty ? null : _message.text,
    );
    if (!mounted) return;
    if (ok != null) {
      await requestViewModel.load();
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Request sent!');
    } else {
      showSnack(
        context,
        requestViewModel.error ?? 'Failed to send request',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final requestViewModel = context.watch<RequestViewModel>();
    final groupVm = context.watch<GroupViewModel>();
    final loading = requestViewModel.isBusy;
    final item = widget.item;
    final scheme = Theme.of(context).colorScheme;
    final hasAnyGroups =
        item.isGroupItem ||
        widget.groupAlternatives.isNotEmpty ||
        groupVm.groups.isNotEmpty;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ScreenHeader(title: 'Make a request'),
                const SizedBox(height: 4),
                Text(
                  _borrowFromGroup
                      ? 'REQUEST DETAILS / 1 OF 2'
                      : 'REQUEST DETAILS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Row(
                    children: [
                      NetImage(
                        url: AppStatic.imageUrl(item.imageUrl),
                        width: 64,
                        height: 64,
                        radius: 14,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.isGroupItem
                                  ? '${item.groupName ?? 'Campus group'} \u00b7 Group'
                                  : '${item.ownerName} \u00b7 Peer',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                            if (widget.groupAlternatives.isNotEmpty &&
                                !item.isGroupItem) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Also available from campus groups',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.minBorrowerRating > 0) ...[
                  const SizedBox(height: 12),
                  InfoBanner(
                    icon: Icons.verified_user_outlined,
                    text:
                        'Requires a minimum borrower rating of ${item.minBorrowerRating.toStringAsFixed(1)} \u2605.',
                  ),
                ],
                if (item.pickupZone != null && item.pickupZone!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  InfoBanner(
                    icon: Icons.place_outlined,
                    text: 'Pickup zone: ${item.pickupZone}',
                  ),
                ],
                const SizedBox(height: 20),

                Text(
                  'Who would you like to borrow from?',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                _BorrowModeCard(
                  icon: Icons.person_outline,
                  title: 'Peer-to-Peer',
                  subtitle: 'Borrow from an individual student',
                  caption: item.isGroupItem
                      ? 'This listing belongs to a group'
                      : '${item.ownerName} \u00b7 Verified student',
                  selected: !_borrowFromGroup,
                  enabled: !item.isGroupItem,
                  onTap: () => setState(() => _borrowFromGroup = false),
                ),
                const SizedBox(height: 10),
                _BorrowModeCard(
                  icon: Icons.groups_outlined,
                  title: 'Peer-to-Group',
                  subtitle: 'Borrow from a college group or club',
                  caption: hasAnyGroups
                      ? 'A group coordinator will approve your request.'
                      : 'No campus groups available right now.',
                  selected: _borrowFromGroup,
                  enabled: hasAnyGroups,
                  onTap: () => setState(() => _borrowFromGroup = true),
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _startDate,
                        label: 'Pickup date',
                        hint: 'YYYY-MM-DD',
                        readOnly: true,
                        onTap: () => _pickDate(_startDate),
                        suffixIcon: Icons.calendar_today,
                        validator: (v) =>
                            v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _endDate,
                        label: 'Return date',
                        hint: 'YYYY-MM-DD',
                        readOnly: true,
                        onTap: () => _pickDate(_endDate),
                        suffixIcon: Icons.calendar_today,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          final start = Fmt.parseDay(_startDate.text);
                          final end = Fmt.parseDay(v);
                          if (start != null &&
                              end != null &&
                              end.isBefore(start)) {
                            return 'Must be after pickup';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Cost estimate for the dates picked so far
                if (_estimate() case final estimate?) ...[
                  CostEstimateCard(estimate: estimate),
                  const SizedBox(height: 16),
                ],

                // Message
                AppTextField(
                  controller: _message,
                  label: 'Note to the lender (optional)',
                  hint: 'Tell the lender what project or course you need this for...',
                  maxLines: 3,
                ),
                const SizedBox(height: 20),

                if (_borrowFromGroup)
                  const InfoBanner(
                    icon: Icons.groups_outlined,
                    text:
                        'Your request will go to the selected group coordinator.',
                  ),

                const SizedBox(height: 20),
                PrimaryButton(
                  text: _borrowFromGroup ? 'Choose a group' : 'Send Request',
                  icon: Icons.arrow_forward,
                  isLoading: loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BorrowModeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String caption;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _BorrowModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.caption,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primaryContainer.withValues(alpha: 0.45)
                : scheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      caption,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: selected ? scheme.primary : scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
