import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/order_status.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/order.dart';
import '../../auth/application/auth_controller.dart';

class RiderRepository {
  RiderRepository(this._dio);

  final Dio _dio;

  /// Live: assigned deliveries + available READY_FOR_PICKUP for the store.
  Future<List<Order>> fetchDeliveries({String? storeId}) async {
    try {
      if (AppConfig.useMockApis) {
        final response = await _dio.get<dynamic>(ApiEndpoints.riderOrders);
        return parseObjectList(response.data).map(Order.fromJson).toList();
      }

      final mineResponse = await _dio.get<dynamic>(ApiEndpoints.riderOrders);
      final availableResponse = await _dio.get<dynamic>(
        ApiEndpoints.riderOrdersAvailable,
      );

      final byId = <String, Order>{};
      for (final order
          in parseObjectList(mineResponse.data).map(Order.fromJson)) {
        byId[order.id] = order;
      }
      for (final order
          in parseObjectList(availableResponse.data).map(Order.fromJson)) {
        final existing = byId[order.id];
        if (existing == null) {
          byId[order.id] = order;
        } else if (order.hasAssignedRider && !existing.hasAssignedRider) {
          byId[order.id] = order;
        }
      }

      final orders = byId.values.toList()
        ..sort((a, b) {
          final rank = _riderSortRank(a) - _riderSortRank(b);
          if (rank != 0) return rank;
          return (b.createdAt ?? '').compareTo(a.createdAt ?? '');
        });
      return orders;
    } on DioException catch (e) {
      throw _error(e, 'Failed to load deliveries');
    }
  }

  int _riderSortRank(Order order) {
    if (order.status == OrderStatus.outForDelivery) return 0;
    if (order.hasAssignedRider) return 1;
    if (order.status == OrderStatus.readyForPickup) return 2;
    return 3;
  }

  Future<Order> fetchOrder(String orderId) async {
    try {
      final path = AppConfig.useMockApis
          ? ApiEndpoints.order(orderId)
          : ApiEndpoints.riderOrder(orderId);
      final response = await _dio.get<Map<String, dynamic>>(path);
      return Order.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _error(e, 'Failed to load delivery');
    }
  }

  Future<Order> acceptOrder(String orderId) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        ApiEndpoints.riderOrderAccept(orderId),
      );
      return Order.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _error(e, 'Failed to accept order');
    }
  }

  Future<Order> patchStatus({
    required String orderId,
    required String toStatus,
    String? currentStatus,
  }) async {
    try {
      if (AppConfig.useMockApis) {
        final response = await _dio.patch<Map<String, dynamic>>(
          ApiEndpoints.riderOrderStatus(orderId),
          data: {'status': toStatus},
        );
        return Order.fromJson(response.data ?? const {});
      }

      // Live Order API: accept / pickup / deliver instead of generic status.
      if (toStatus == OrderStatus.outForDelivery ||
          (currentStatus == OrderStatus.readyForPickup &&
              toStatus == OrderStatus.outForDelivery)) {
        final response = await _dio.patch<Map<String, dynamic>>(
          ApiEndpoints.riderOrderPickup(orderId),
        );
        return Order.fromJson(response.data ?? const {});
      }
      if (toStatus == OrderStatus.delivered) {
        final response = await _dio.patch<Map<String, dynamic>>(
          ApiEndpoints.riderOrderDeliver(orderId),
        );
        return Order.fromJson(response.data ?? const {});
      }
      if (toStatus == OrderStatus.assigned ||
          toStatus == OrderStatus.readyForPickup) {
        return acceptOrder(orderId);
      }

      throw ApiException(message: 'Unsupported rider status: $toStatus');
    } on DioException catch (e) {
      throw _error(e, 'Failed to update delivery status');
    }
  }

  ApiException _error(DioException e, String fallback) {
    final data = e.response?.data;
    final message = data is Map && data['message'] is String
        ? data['message'] as String
        : e.message;
    return ApiException(
      message: message ?? fallback,
      statusCode: e.response?.statusCode,
    );
  }
}

final riderRepositoryProvider = Provider<RiderRepository>((ref) {
  return RiderRepository(ref.watch(dioProvider));
});

final riderStoreIdProvider = Provider<String?>((ref) {
  return ref.watch(authControllerProvider).user?.storeId;
});

final riderDeliveriesProvider =
    FutureProvider.autoDispose<List<Order>>((ref) {
  final storeId = ref.watch(riderStoreIdProvider);
  if (storeId == null || storeId.isEmpty) {
    throw const ApiException(message: 'Rider store mapping is missing');
  }
  return ref.watch(riderRepositoryProvider).fetchDeliveries(storeId: storeId);
});

final riderOrderDetailProvider =
    FutureProvider.autoDispose.family<Order, String>((ref, orderId) {
  return ref.watch(riderRepositoryProvider).fetchOrder(orderId);
});
