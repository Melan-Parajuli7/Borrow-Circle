import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/group_model.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/group_viewmodel.dart';
import '../widgets/app_widgets.dart';
import './groups_screen.dart';

/// Browse and join campus lending groups.
class JoinGroupScreen extends StatefulWidget {
  const JoinGroupScreen({super.key});

  @override
  State<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends State<JoinGroupScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<GroupModel> _filter(List<GroupModel> groups) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return groups;
    return groups.where((g) {
      if (g.name.toLowerCase().contains(q)) return true;
      return g.items.any((i) => i.title.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ctrl = context.watch<GroupViewModel>();
    final me = context.watch<AuthViewModel>().user?.id ?? 0;
    final filtered = _filter(ctrl.groups);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Join a group'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search campus clubs or items...',
                  prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: ctrl.isLoading && ctrl.groups.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                  ? const EmptyState(
                      icon: Icons.groups_outlined,
                      title: 'No matching groups',
                      message:
                          'Try a different search or create a new campus group.',
                    )
                  : RefreshIndicator(
                      onRefresh: ctrl.load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final group = filtered[i];
                          final isAdmin = ctrl.isAdminOf(group, me);
                          final isJoined = ctrl.isJoined(group.name);
                          final coordinators = group.items
                              .map((it) => it.ownerName.trim())
                              .where((n) => n.isNotEmpty)
                              .toSet()
                              .join(', ');

                          return AppCard(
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
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                            '${group.itemCount} items \u00b7 ${group.availableCount} available',
                                            style: TextStyle(
                                              color: scheme.onSurfaceVariant,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PillTag(
                                      text: isAdmin
                                          ? 'Admin'
                                          : (isJoined ? 'Member' : 'Open'),
                                      bg: isAdmin || isJoined
                                          ? scheme.primaryContainer
                                          : scheme.surfaceContainer,
                                      fg: isAdmin || isJoined
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                                if (coordinators.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'Coordinators: $coordinators',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                                        onPressed: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                GroupInventoryScreen(
                                                  group: group,
                                                ),
                                          ),
                                        ),
                                        child: const Text('View inventory'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: isAdmin
                                          ? FilledButton(
                                              onPressed: null,
                                              child: const Text('Coordinator'),
                                            )
                                          : isJoined
                                          ? OutlinedButton.icon(
                                              onPressed: () async {
                                                await ctrl.leaveGroup(
                                                  group.name,
                                                );
                                                if (!context.mounted) return;
                                                showSnack(
                                                  context,
                                                  'Left ${group.name}',
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.check,
                                                size: 18,
                                              ),
                                              label: const Text('Joined'),
                                            )
                                          : ElevatedButton.icon(
                                              onPressed: () async {
                                                await ctrl.joinGroup(
                                                  group.name,
                                                );
                                                if (!context.mounted) return;
                                                showSnack(
                                                  context,
                                                  'Joined ${group.name}!',
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.group_add_outlined,
                                                size: 18,
                                              ),
                                              label: const Text('Join group'),
                                            ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
