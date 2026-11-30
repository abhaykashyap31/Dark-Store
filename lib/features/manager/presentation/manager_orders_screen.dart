import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_role.dart';
import '../../../core/constants/order_status.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/models/app_user.dart';
import '../../../shared/models/order.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_error_view.dart';
import '../../../shared/widgets/role_shell_scaffold.dart';
import '../../user/application/catalog_repository.dart';
import '../application/manager_repository.dart';

class ManagerOrdersScreen extends ConsumerStatefulWidget {
  const ManagerOrdersScreen({super.key});

  @override
  ConsumerState<ManagerOrdersScreen> createState() =>
      _ManagerOrdersScreenState();
}

class _ManagerOrdersScreenState extends ConsumerState<ManagerOrdersScreen> {
  String? _statusFilter;
  String? _assigningOrderId;

  static const _filters = <String?>[
    null,
    OrderStatus.placed,
    OrderStatus.confirmed,
    OrderStatus.preparing,
    OrderStatus.readyForPickup,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
  ];

  Future<void> _assignRider(Order order) async {
    final storeId = ref.read(managerStoreIdProvider);
    if (storeId == null) return;

    List<AppUser> riders;
    try {
      riders = await ref.read(managerRidersProvider.future);
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException ? e.message : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    if (!mounted) return;
    if (riders.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active riders for this store. Ask an admin to create one.'),
        ),
      );
      return;
    }

    final selected = await showDialog<AppUser>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Assign rider'),
        children: [
          for (final rider in riders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, rider),
              child: Text('${rider.name} (${rider.email})'),
            ),
        ],
      ),
    );
    if (selected == null) return;

    setState(() => _assigningOrderId = order.id);
    try {
      final updated = await ref.read(managerRepositoryProvider).assignRider(
            orderId: order.id,
            storeId: storeId,
            riderId: selected.id,
          );
      ref.invalidate(managerOrdersProvider(_statusFilter));
      ref.invalidate(managerOrderDetailProvider(order.id));
      if (!mounted) return;
      final label = updated.assignedRiderName ?? selected.name;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Assigned to $label')),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException ? e.message : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _assigningOrderId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storeId = ref.watch(managerStoreIdProvider);
    final ordersAsync = ref.watch(managerOrdersProvider(_statusFilter));

    final storeName = ref.watch(storesProvider).maybeWhen(
          data: (stores) {
            for (final store in stores) {
              if (store.id == storeId) return store.name;
            }
            return null;
          },
          orElse: () => null,
        );

    return RoleShellScaffold(
      role: AppRole.manager,
      title: storeName == null ? 'Order queue' : '$storeName orders',
      actions: [
        HeaderActionButton(
          icon: Icons.home_outlined,
          label: 'Home',
          onPressed: () => context.go('/manager'),
        ),
      ],
      body: storeId == null
          ? const AppEmptyState(
              title: 'Missing storeId',
              subtitle: 'Cannot load queue without store mapping',
            )
          : Column(
              children: [
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    children: [
                      for (final status in _filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              status == null
                                  ? 'All'
                                  : OrderStatus.label(status),
                            ),
                            selected: _statusFilter == status,
                            onSelected: (_) {
                              setState(() => _statusFilter = status);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ordersAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => AppErrorView(
                      message: error.toString(),
                      onRetry: () =>
                          ref.invalidate(managerOrdersProvider(_statusFilter)),
                    ),
                    data: (orders) {
                      // Client-side safety filter (also applied by Gateway mock).
                      final filtered = _statusFilter == null
                          ? orders
                          : orders
                              .where((o) => o.status == _statusFilter)
                              .toList();
                      if (filtered.isEmpty) {
                        return AppEmptyState(
                          title: _statusFilter == null
                              ? 'No orders in this queue'
                              : 'No ${OrderStatus.label(_statusFilter!)} orders',
                          icon: Icons.inbox_outlined,
                        );
                      }
                      return RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(managerOrdersProvider(_statusFilter));
                          await ref.read(
                            managerOrdersProvider(_statusFilter).future,
                          );
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final order = filtered[index];
                            final canAssign =
                                OrderStatus.canAssignRider(order.status) &&
                                    !order.hasAssignedRider;
                            final assigning = _assigningOrderId == order.id;
                            return Card(
                              child: ListTile(
                                title: Text(order.orderNumber),
                                subtitle: Text(
                                  [
                                    OrderStatus.label(order.status),
                                    if (order.hasAssignedRider)
                                      order.assignedRiderLabel ?? 'Rider assigned',
                                    order.customerName ?? 'Customer',
                                    order.totalLabel,
                                  ].join(' · '),
                                ),
                                trailing: canAssign
                                    ? TextButton.icon(
                                        onPressed:
                                            assigning ? null : () => _assignRider(order),
                                        icon: assigning
                                            ? const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.delivery_dining_outlined,
                                              ),
                                        label: const Text('Assign'),
                                      )
                                    : const Icon(Icons.chevron_right),
                                onTap: () => context.go(
                                  '/manager/orders/${order.id}',
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
