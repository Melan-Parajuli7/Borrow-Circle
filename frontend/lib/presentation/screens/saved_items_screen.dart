import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/item_model.dart';
import '../viewmodels/favorites_viewmodel.dart';
import '../viewmodels/item_viewmodel.dart';
import '../widgets/app_widgets.dart';
import './item_details_screen.dart';

/// Screen displaying items saved / bookmarked by the current user.
class SavedItemsScreen extends StatefulWidget {
  const SavedItemsScreen({super.key});

  @override
  State<SavedItemsScreen> createState() => _SavedItemsScreenState();
}

class _SavedItemsScreenState extends State<SavedItemsScreen> {
  final Map<int, ItemModel> _fetched = {};
  bool _loadingMissing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveMissing());
  }

  Future<void> _resolveMissing() async {
    if (!mounted) return;
    final favIds = context.read<FavoritesViewModel>().favoriteIds;
    final known = {
      for (final i in context.read<ItemViewModel>().items) i.id,
      for (final i in context.read<ItemViewModel>().myItems) i.id,
      ..._fetched.keys,
    };
    final missing = favIds.where((id) => !known.contains(id)).toList();
    if (missing.isEmpty) return;

    setState(() => _loadingMissing = true);
    final itemVm = context.read<ItemViewModel>();
    for (final id in missing) {
      final item = await itemVm.getItem(id);
      if (item != null && mounted) {
        _fetched[id] = item;
      }
    }
    if (mounted) setState(() => _loadingMissing = false);
  }

  @override
  Widget build(BuildContext context) {
    final favVm = context.watch<FavoritesViewModel>();
    final itemVm = context.watch<ItemViewModel>();
    final favIds = favVm.favoriteIds;

    final byId = <int, ItemModel>{
      for (final i in itemVm.items) i.id: i,
      for (final i in itemVm.myItems) i.id: i,
      ..._fetched,
    };

    final savedItems = favIds
        .map((id) => byId[id])
        .whereType<ItemModel>()
        .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Saved items'),
            Expanded(
              child: _loadingMissing && savedItems.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : savedItems.isEmpty
                  ? const EmptyState(
                      icon: Icons.favorite_border,
                      title: 'No saved items yet',
                      message:
                          'Tap the heart icon on any item to bookmark it for later.',
                    )
                  : RefreshIndicator(
                      onRefresh: () async {
                        await itemVm.load();
                        await _resolveMissing();
                      },
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              mainAxisExtent: 278,
                            ),
                        itemCount: savedItems.length,
                        itemBuilder: (context, i) {
                          final item = savedItems[i];
                          return Stack(
                            children: [
                              ItemCard(
                                item: item,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ItemDetailsScreen(item: item),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Material(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surface
                                      .withValues(alpha: 0.9),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => favVm.toggle(item.id),
                                    child: Padding(
                                      padding: const EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.favorite,
                                        size: 18,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
