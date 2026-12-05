import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/group_model.dart';
import '../../data/models/loan_model.dart';
import '../../data/models/request_model.dart';
import '../utils/format.dart';
import '../viewmodels/group_viewmodel.dart';
import '../viewmodels/item_viewmodel.dart';
import '../viewmodels/loan_viewmodel.dart';
import '../viewmodels/request_viewmodel.dart';
import '../widgets/app_widgets.dart';
import './add_item_screen.dart';
import './item_details_screen.dart';

/// Coordinator management screen for a campus group (inventory, pending
/// group requests, and active group loans).
class ManageGroupScreen extends StatefulWidget {
  final GroupModel group;

  const ManageGroupScreen({super.key, required this.group});

  @override
  State<ManageGroupScreen> createState() => _ManageGroupScreenState();
}

class _ManageGroupScreenState extends State<ManageGroupScreen> {
  Future<void> _refresh() async {
    await Future.wait([
      context.read<GroupViewModel>().load(),
      context.read<RequestViewModel>().load(),
      context.read<LoanViewModel>().load(),
    ]);
  }

  Future<void> _handleRequest(RequestModel req, bool approve) async {
    final reqVm = context.read<RequestViewModel>();
    final ok = approve ? await reqVm.approve(req.id) : await reqVm.reject(req.id);
    if (!mounted) return;
    if (ok) {
      await _refresh();
      if (!mounted) return;
      showSnack(
        context,
        approve ? 'Request approved!' : 'Request declined',
      );
    } else {
      showSnack(
        context,
        reqVm.error ?? 'Could not update request',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groupVm = context.watch<GroupViewModel>();
    final reqVm = context.watch<RequestViewModel>();
    final loanVm = context.watch<LoanViewModel>();

    // Use the latest GroupModel snapshot from GroupViewModel if reloaded.
    final liveGroup = groupVm.groups.firstWhere(
      (g) => g.name.toLowerCase() == widget.group.name.toLowerCase(),
      orElse: () => widget.group,
    );

    final itemIds = liveGroup.items.map((i) => i.id).toSet();
    final pendingRequests = reqVm.received
        .where((r) => itemIds.contains(r.itemId) && r.isPending)
        .toList();
    final activeLoans = <LoanModel>[
      ...loanVm.activeLending.where((l) => itemIds.contains(l.itemId)),
      ...loanVm.activeBorrowing.where((l) => itemIds.contains(l.itemId)),
    ];
    final coordinators = liveGroup.items
        .map((i) => i.ownerName.trim())
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: liveGroup.name,
              trailing: SquareIconButton(
                icon: Icons.add,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          AddItemScreen(presetGroupName: liveGroup.name),
                    ),
                  );
                  if (mounted) await _refresh();
                },
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    // Overview summary card
                    AppCard(
                      color: scheme.primaryContainer,
                      borderColor: scheme.primaryContainer,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                height: 50,
                                width: 50,
                                decoration: BoxDecoration(
                                  color: scheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  Icons.groups_outlined,
                                  color: scheme.primary,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Group Coordinator View',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${liveGroup.itemCount} items \u00b7 ${liveGroup.availableCount} available \u00b7 ${activeLoans.length} active loan${activeLoans.length == 1 ? '' : 's'}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (coordinators.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Coordinators: ${coordinators.join(', ')}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      text: 'Add item to ${liveGroup.name}',
                      icon: Icons.add,
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                AddItemScreen(presetGroupName: liveGroup.name),
                          ),
                        );
                        if (mounted) await _refresh();
                      },
                    ),

                    // Pending group requests
                    const SizedBox(height: 22),
                    SectionHeader(
                      title: 'Pending requests',
                      actionText: '${pendingRequests.length}',
                    ),
                    const SizedBox(height: 10),
                    if (pendingRequests.isEmpty)
                      AppCard(
                        child: Text(
                          'No pending borrow requests for ${liveGroup.name}.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      )
                    else
                      for (final req in pendingRequests) ...[
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  UserAvatar(
                                    name: req.requesterName,
                                    avatar: req.requesterAvatar,
                                    radius: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          req.itemTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          '${req.requesterName} \u00b7 ${Fmt.range(req.startDate, req.endDate)}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (req.message != null &&
                                  req.message!.trim().isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '"${req.message!.trim()}"',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: reqVm.isBusy
                                          ? null
                                          : () => _handleRequest(req, false),
                                      child: const Text('Decline'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: reqVm.isBusy
                                          ? null
                                          : () => _handleRequest(req, true),
                                      child: const Text('Approve'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                    // Group inventory
                    const SizedBox(height: 14),
                    SectionHeader(
                      title: 'Shared inventory',
                      actionText: '${liveGroup.itemCount} items',
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: 278,
                          ),
                      itemCount: liveGroup.items.length,
                      itemBuilder: (context, i) {
                        final item = liveGroup.items[i];
                        return ItemCard(
                          item: item,
                          onTap: () async {
                            final itemVm = context.read<ItemViewModel>();
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ItemDetailsScreen(item: item),
                              ),
                            );
                            if (mounted) {
                              await itemVm.load();
                              await _refresh();
                            }
                          },
                        );
                      },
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
