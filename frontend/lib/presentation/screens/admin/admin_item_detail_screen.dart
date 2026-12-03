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
import '../../widgets/admin/admin_page_header.dart';
import '../../widgets/app_widgets.dart';

/// Detail of one listing: read-only fields plus delete.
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AdminItemsViewModel>().loadItem(widget.id);
    });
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
    final narrow = MediaQuery.sizeOf(context).width < 680;
    final pad = narrow ? 16.0 : 28.0;

    return SafeArea(
      child: Column(
        children: [
          AdminPageHeader(
            title: item?.title ?? 'Listing',
            subtitle: item == null
                ? 'Loading listing…'
                : '#${item.id} · Listed by ${item.ownerName}',
            showBack: true,
            badge: item == null
                ? null
                : AdminBadge(
                    status: item.isOnLoan
                        ? 'on_loan'
                        : (item.isAvailable ? 'available' : 'unavailable'),
                    showDot: true,
                  ),
            trailing: AdminRefreshButton(
              loading: vm.isLoading,
              onPressed: () => vm.loadItem(widget.id),
            ),
          ),
          Expanded(
            child: item == null
                ? (vm.error != null
                    ? ErrorState(
                        message: vm.error!,
                        onRetry: () => vm.loadItem(widget.id),
                      )
                    : const Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 20, pad, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final twoCol = constraints.maxWidth >= 760;

                            final leftCol = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (item.imageUrl != null) ...[
                                  Container(
                                    decoration: BoxDecoration(
                                      color: scheme.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: scheme.outlineVariant,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: NetImage(
                                      url: AppStatic.imageUrl(item.imageUrl),
                                      height: 240,
                                      width: double.infinity,
                                      radius: 0,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                AdminDetailCard(
                                  title: 'Listing details',
                                  icon: Icons.inventory_2_outlined,
                                  rows: [
                                    AdminDetailRow(
                                      label: 'Description',
                                      value: Text(
                                        (item.description == null ||
                                                item.description!.trim().isEmpty)
                                            ? '—'
                                            : item.description!,
                                      ),
                                    ),
                                    AdminDetailRow(
                                      label: 'Category',
                                      value: Text(item.category ?? 'Other'),
                                    ),
                                    AdminDetailRow(
                                      label: 'Condition',
                                      value: AdminBadge(status: item.condition),
                                    ),
                                    AdminDetailRow(
                                      label: 'Owner',
                                      value: Text(item.ownerName),
                                    ),
                                    AdminDetailRow(
                                      label: 'Availability',
                                      value: AdminBadge(
                                        status: item.isAvailable
                                            ? 'available'
                                            : 'unavailable',
                                        showDot: true,
                                      ),
                                    ),
                                    AdminDetailRow(
                                      label: 'Group item',
                                      value: Text(
                                        item.isGroupItem
                                            ? 'Yes (${item.groupName ?? ''})'
                                            : 'No',
                                      ),
                                    ),
                                    AdminDetailRow(
                                      label: 'On loan',
                                      value: AdminBadge(
                                        status: item.isOnLoan
                                            ? 'on_loan'
                                            : 'user',
                                        textOverride:
                                            item.isOnLoan ? 'Yes' : 'No',
                                      ),
                                    ),
                                    AdminDetailRow(
                                      label: 'Created',
                                      value: Text(
                                        item.createdAt == null
                                            ? '—'
                                            : Fmt.day(
                                                item.createdAt!.toIso8601String(),
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );

                            final rightCol = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AdminDetailCard(
                                  title: 'Pricing & protection',
                                  icon: Icons.payments_outlined,
                                  rows: [
                                    AdminDetailRow(
                                      label: 'Item value',
                                      value: Text(Fmt.money(item.itemValue)),
                                    ),
                                    AdminDetailRow(
                                      label: 'Deposit',
                                      value: Text(Fmt.money(item.depositAmount)),
                                    ),
                                    AdminDetailRow(
                                      label: 'Per day charge',
                                      value: Text(Fmt.money(item.perDayCharge)),
                                    ),
                                    AdminDetailRow(
                                      label: 'Insurance',
                                      value: Text(Fmt.money(item.insuranceAmount)),
                                    ),
                                    AdminDetailRow(
                                      label: 'Insurance basis',
                                      value: Text(
                                        AppStatic.pretty(item.insuranceType),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: scheme.errorContainer.withValues(
                                      alpha: 0.35,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: scheme.error.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.warning_amber_rounded,
                                            size: 18,
                                            color: scheme.error,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Moderation',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: scheme.error,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Removing this listing permanently deletes the item and its uploaded image.',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          height: 1.4,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      SizedBox(
                                        height: 44,
                                        child: FilledButton.icon(
                                          onPressed:
                                              vm.isLoading ? null : _delete,
                                          style: FilledButton.styleFrom(
                                            backgroundColor: scheme.error,
                                            foregroundColor: scheme.onError,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Delete listing'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );

                            if (twoCol) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 6, child: leftCol),
                                  const SizedBox(width: 18),
                                  Expanded(flex: 5, child: rightCol),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                leftCol,
                                const SizedBox(height: 16),
                                rightCol,
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
