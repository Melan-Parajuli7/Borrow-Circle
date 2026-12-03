import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_static.dart';
import '../../../presentation/routes/admin_routes.dart';
import '../../../presentation/utils/format.dart';
import '../../viewmodels/admin_items_viewmodel.dart';
import '../../widgets/admin/admin_badge.dart';
import '../../widgets/admin/admin_detail_card.dart';
import '../../widgets/admin/admin_gate.dart';
import '../../widgets/admin/admin_layout.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one listing: read-only fields plus delete. Mirrors the React
/// `/items/:id` page.
class AdminItemDetailScreen extends StatelessWidget {
  const AdminItemDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as int;
    return AdminLayout(
      currentRoute: AdminRoutes.items,
      body: AdminGate(child: _ItemDetailBody(id: id)),
    );
  }
}

class _ItemDetailBody extends StatefulWidget {
  final int id;
  const _ItemDetailBody({required this.id});

  @override
  State<_ItemDetailBody> createState() => _ItemDetailBodyState();
}

class _ItemDetailBodyState extends State<_ItemDetailBody> {
  @override
  void initState() {
    super.initState();
    // The list screen navigates here with the id; load the single record for
    // direct URL visits too.
    context.read<AdminItemsViewModel>().loadItem(widget.id);
  }

  Future<void> _delete() async {
    final item = context.read<AdminItemsViewModel>().selectedItem;
    if (item == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete item?'),
        content: Text(
          'Deleting "${item.title}" removes the listing and its image. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final success =
        await context.read<AdminItemsViewModel>().removeItem(item.id);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AdminRoutes.items,
        (route) => false,
      );
    } else {
      showSnack(
        context,
        context.read<AdminItemsViewModel>().error ?? 'Failed to delete item',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminItemsViewModel>();
    final item = vm.selectedItem;
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Column(
        children: [
          const ScreenHeader(title: 'Listing', showBack: true),
          Expanded(
            child: item == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '#${item.id}  ·  by ${item.ownerName}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        if (item.imageUrl != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              '${AppStatic.host}${item.imageUrl}',
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                height: 200,
                                color: scheme.surfaceContainer,
                                child: Icon(
                                  Icons.image_outlined,
                                  color: scheme.onSurfaceVariant,
                                  size: 48,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Description',
                              value: Text(
                                item.description ?? '—',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Category',
                              value: Text(
                                item.category ?? 'Other',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Condition',
                              value: AdminBadge(status: item.condition),
                            ),
                            AdminDetailRow(
                              label: 'Owner',
                              value: Text(
                                item.ownerName,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Availability',
                              value: AdminBadge(
                                status: item.isAvailable ? 'available' : 'unavailable',
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Group item',
                              value: Text(
                                item.isGroupItem ? 'Yes (${item.groupName ?? ''})' : 'No',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'On loan',
                              value: Text(
                                item.isOnLoan ? 'Yes' : 'No',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Created',
                              value: Text(
                                item.createdAt == null
                                    ? '—'
                                    : '${Fmt.day(item.createdAt!.toIso8601String())}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Pricing',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 10),
                        AdminDetailCard(
                          rows: [
                            AdminDetailRow(
                              label: 'Item value',
                              value: Text(
                                Fmt.money(item.itemValue),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Deposit',
                              value: Text(
                                Fmt.money(item.depositAmount),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Per day charge',
                              value: Text(
                                Fmt.money(item.perDayCharge),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Insurance',
                              value: Text(
                                Fmt.money(item.insuranceAmount),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            AdminDetailRow(
                              label: 'Insurance basis',
                              value: Text(
                                AppStatic.pretty(item.insuranceType),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: FilledButton(
                            onPressed: vm.isLoading ? null : _delete,
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.error,
                            ),
                            child: const Text('Delete listing'),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
