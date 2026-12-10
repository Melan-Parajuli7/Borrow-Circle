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

/// Step 2 of 2 in a Peer-to-Group borrow request flow: choose which campus
/// group to send the borrow request to.
class ChooseGroupScreen extends StatefulWidget {
  final ItemModel item;
  final String startDate;
  final String endDate;
  final String? message;
  final List<GroupModel> groups;
  final bool hasExactMatches;

  const ChooseGroupScreen({
    super.key,
    required this.item,
    required this.startDate,
    required this.endDate,
    this.message,
    required this.groups,
    this.hasExactMatches = true,
  });

  @override
  State<ChooseGroupScreen> createState() => _ChooseGroupScreenState();
}

class _ChooseGroupScreenState extends State<ChooseGroupScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    // Prefer a group that currently matches widget.item.groupName or has an
    // available item that is not owned by the user.
    final preset = widget.item.groupName?.trim().toLowerCase();
    if (preset != null && preset.isNotEmpty) {
      final idx = widget.groups.indexWhere(
        (g) => g.name.trim().toLowerCase() == preset,
      );
      if (idx != -1) {
        _selectedIndex = idx;
        return;
      }
    }
    final availIdx = widget.groups.indexWhere((g) => g.availableCount > 0);
    if (availIdx != -1) _selectedIndex = availIdx;
  }

  List<ItemModel> _candidateItems(GroupModel group, int myId) {
    final titleLower = widget.item.title.trim().toLowerCase();
    final exact = group.items
        .where(
          (i) =>
              i.isAvailable &&
              i.ownerId != myId &&
              i.title.trim().toLowerCase() == titleLower,
        )
        .toList();
    if (exact.isNotEmpty) return exact;
    return group.items
        .where((i) => i.isAvailable && i.ownerId != myId)
        .toList();
  }

  Future<void> _submit() async {
    if (widget.groups.isEmpty) return;
    final meId = context.read<AuthViewModel>().user?.id ?? 0;
    final group = widget.groups[_selectedIndex];
    final candidates = _candidateItems(group, meId);
    if (candidates.isEmpty) {
      showSnack(
        context,
        'No available item to borrow from ${group.name} right now.',
        isError: true,
      );
      return;
    }

    final target = candidates.first;
    final requestVm = context.read<RequestViewModel>();
    final created = await requestVm.createRequest(
      itemId: target.id,
      startDate: widget.startDate,
      endDate: widget.endDate,
      message: widget.message,
    );
    if (!mounted) return;
    if (created != null) {
      await requestVm.load();
      if (!mounted) return;
      Navigator.pop(context, group.name);
    } else {
      showSnack(
        context,
        requestVm.error ?? 'Failed to send group request',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groupVm = context.watch<GroupViewModel>();
    final requestVm = context.watch<RequestViewModel>();
    final myId = context.watch<AuthViewModel>().user?.id ?? 0;
    final loading = requestVm.isBusy;

    final selectedGroup = widget.groups.isNotEmpty
        ? widget.groups[_selectedIndex]
        : null;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Choose a group'),
            Expanded(
              child: widget.groups.isEmpty
                  ? const EmptyState(
                      icon: Icons.groups_outlined,
                      title: 'No campus groups found',
                      message:
                          'There are no campus groups lending items right now.',
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SELECT GROUP / 2 OF 2',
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
                                  url: AppStatic.imageUrl(widget.item.imageUrl),
                                  width: 68,
                                  height: 68,
                                  radius: 14,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: scheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.groups_outlined,
                                            size: 16,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              '${widget.groups.length} campus group${widget.groups.length == 1 ? '' : 's'} \u00b7 Group',
                                              style: TextStyle(
                                                color: scheme.onSurfaceVariant,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Requested dates: ${Fmt.range(widget.startDate, widget.endDate)}',
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            widget.hasExactMatches
                                ? 'These campus groups lend this item. Choose one to send your request to.'
                                : 'Choose a campus group to send your request to.',
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0; i < widget.groups.length; i++) ...[
                            _SelectableGroupCard(
                              group: widget.groups[i],
                              selected: i == _selectedIndex,
                              isMember: groupVm.isMemberOf(
                                widget.groups[i],
                                myId,
                              ),
                              availableCount: _candidateItems(
                                widget.groups[i],
                                myId,
                              ).length,
                              onTap: () => setState(() => _selectedIndex = i),
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 4),
                          const InfoBanner(
                            icon: Icons.groups_outlined,
                            text:
                                'Group loans work just like peer loans. A coordinator approves the request and arranges pickup.',
                          ),
                        ],
                      ),
                    ),
            ),
            if (selectedGroup != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  children: [
                    Text(
                      "Request goes to ${selectedGroup.name}'s coordinator",
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    PrimaryButton(
                      text: 'Send Group Request',
                      icon: Icons.send_outlined,
                      isLoading: loading,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectableGroupCard extends StatelessWidget {
  final GroupModel group;
  final bool selected;
  final bool isMember;
  final int availableCount;
  final VoidCallback onTap;

  const _SelectableGroupCard({
    required this.group,
    required this.selected,
    required this.isMember,
    required this.availableCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final coordinator = group.items
        .map((i) => i.ownerName.trim())
        .firstWhere((n) => n.isNotEmpty, orElse: () => 'Group coordinator');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer.withValues(alpha: 0.45)
              : scheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.groups_outlined,
                    color: scheme.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${group.itemCount} item${group.itemCount == 1 ? '' : 's'} \u00b7 ${isMember ? "You're a member" : 'Open to campus'}',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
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
            const SizedBox(height: 12),
            Row(
              children: [
                const PillTag(
                  text: 'Group lender',
                  icon: Icons.groups_outlined,
                ),
                const Spacer(),
                Text(
                  availableCount > 0
                      ? '$availableCount available'
                      : 'All items on loan',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: availableCount > 0
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Coordinator \u00b7 $coordinator',
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
