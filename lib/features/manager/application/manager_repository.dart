import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/app_user.dart';
import '../../../shared/models/inventory_item.dart';
import '../../../shared/models/order.dart';
import '../../auth/application/auth_controller.dart';

class ManagerRepository {
  ManagerRepository(this._dio);

  final Dio _dio;

  Future<List<Order>> fetchOrders({
    required String storeId,
    String? status,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.managerOrders,
        queryParameters: {
          if (AppConfig.useMockApis) 'storeId': storeId,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      return parseObjectList(response.data).map(Order.fromJson).toList();
    } on DioException catch (e) {
      throw _error(e, 'Failed to load store orders');
    }
  }

  Future<Order> fetchOrder(String orderId) async {
    try {
      final path = AppConfig.useMockApis
          ? ApiEndpoints.order(orderId)
          : ApiEndpoints.managerOrder(orderId);
      final response = await _dio.get<Map<String, dynamic>>(path);
      return Order.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _error(e, 'Failed to load order');
    }
  }

  Future<Order> patchStatus({
    required String orderId,
    required String toStatus,
    required String storeId,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        ApiEndpoints.managerOrderStatus(orderId),
        data: AppConfig.useMockApis
            ? {'status': toStatus, 'storeId': storeId}
            : {'status': toStatus},
      );
      return Order.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _error(e, 'Failed to update order status');
    }
  }

  Future<Order> assignRider({
    required String orderId,
    required String storeId,
    required String riderId,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.managerAssignRider(orderId),
        data: AppConfig.useMockApis
            ? {'storeId': storeId, 'riderId': riderId}
            : {'riderId': riderId},
      );
      return Order.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _error(e, 'Failed to assign rider');
    }
  }

  Future<List<AppUser>> fetchStoreRiders(String storeId) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.managerRiders,
        queryParameters: {'storeId': storeId},
      );
      return parseObjectList(response.data)
          .map(AppUser.fromJson)
          .where((rider) => rider.active)
          .where((rider) =>
              storeId.isEmpty ||
              rider.storeId == null ||
              rider.storeId == storeId)
          .toList();
    } on DioException catch (e) {
      throw _error(e, 'Failed to load riders');
    }
  }

  Future<List<InventoryItem>> fetchInventory(String storeId) async {
    try {
      final inventoryResponse = await _dio.get<dynamic>(
        ApiEndpoints.inventory,
        queryParameters: {'storeId': storeId},
      );
      final rows = parseObjectList(inventoryResponse.data);
      if (rows.isEmpty) return const [];

      final catalogById = await _productCatalogById();
      return rows.map((row) {
        final productId = '${row['productId'] ?? ''}';
        final catalog = catalogById[productId];
        return InventoryItem.fromJson({
          ...row,
          'name': catalog?['name'] ?? row['name'] ?? productId,
          'sku': catalog?['sku'] ?? row['sku'],
        });
      }).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    } on DioException catch (e) {
      throw _error(e, 'Failed to load inventory');
    }
  }

  Future<InventoryItem> updateInventory({
    required String storeId,
    required String productId,
    double? price,
    int? stockQty,
    int? lowStockThreshold,
  }) async {
    try {
      final Map<String, dynamic> data;
      final Response<Map<String, dynamic>> response;
      if (AppConfig.useMockApis) {
        data = {
          'storeId': storeId,
          if (price != null) 'price': price,
          if (stockQty != null) 'stockQty': stockQty,
          if (lowStockThreshold != null) 'lowStockThreshold': lowStockThreshold,
        };
        response = await _dio.put<Map<String, dynamic>>(
          ApiEndpoints.inventoryProduct(productId),
          data: data,
        );
      } else {
        data = {
          'storeId': storeId,
          'productId': productId,
          'price': price ?? 0,
          'onHand': stockQty ?? 0,
          'lowStockThreshold': lowStockThreshold ?? 10,
        };
        response = await _dio.put<Map<String, dynamic>>(
          ApiEndpoints.inventory,
          data: data,
        );
      }
      final catalogById = await _productCatalogById();
      final body = response.data ?? const <String, dynamic>{};
      final catalog = catalogById[productId];
      return InventoryItem.fromJson({
        ...body,
        'name': catalog?['name'] ?? body['name'] ?? productId,
        'sku': catalog?['sku'] ?? body['sku'],
      });
    } on DioException catch (e) {
      throw _error(e, 'Failed to update inventory');
    }
  }

  Future<List<Map<String, dynamic>>> fetchAvailableProducts(
    String storeId,
  ) async {
    try {
      if (AppConfig.useMockApis) {
        final response = await _dio.get<dynamic>(
          ApiEndpoints.inventoryAvailableProducts,
          queryParameters: {'storeId': storeId},
        );
        return parseObjectList(response.data);
      }

      final inventory = await fetchInventory(storeId);
      final inStockIds = inventory.map((item) => item.productId).toSet();
      final products = await _dio.get<dynamic>(ApiEndpoints.products);
      return parseObjectList(products.data)
          .where((p) => p['active'] != false)
          .where((p) => !inStockIds.contains('${p['id']}'))
          .map(
            (p) => {
              'productId': '${p['id']}',
              'name': p['name'],
              'sku': p['sku'],
              'price': p['basePrice'] ?? p['price'] ?? 0,
            },
          )
          .toList();
    } on DioException catch (e) {
      throw _error(e, 'Failed to load available products');
    }
  }

  Future<InventoryItem> addInventoryItem({
    required String storeId,
    String? productId,
    String? name,
    String? sku,
    required double price,
    required int stockQty,
    int lowStockThreshold = 10,
  }) async {
    try {
      if (AppConfig.useMockApis) {
        final response = await _dio.post<Map<String, dynamic>>(
          ApiEndpoints.inventory,
          data: {
            'storeId': storeId,
            if (productId != null) 'productId': productId,
            if (name != null) 'name': name,
            if (sku != null) 'sku': sku,
            'price': price,
            'stockQty': stockQty,
            'lowStockThreshold': lowStockThreshold,
          },
        );
        return InventoryItem.fromJson(response.data ?? const {});
      }

      if (productId == null || productId.isEmpty) {
        throw const ApiException(
          message: 'Select a catalog product to add to this store',
        );
      }

      return await updateInventory(
        storeId: storeId,
        productId: productId,
        price: price,
        stockQty: stockQty,
        lowStockThreshold: lowStockThreshold,
      );
    } on DioException catch (e) {
      throw _error(e, 'Failed to add inventory item');
    }
  }

  Future<List<InventoryItem>> fetchAlerts(String storeId) async {
    try {
      final response = await _dio.get<dynamic>(
        AppConfig.useMockApis
            ? ApiEndpoints.inventoryAlerts
            : ApiEndpoints.inventoryLowStock,
        queryParameters: {'storeId': storeId},
      );
      final rows = parseObjectList(response.data);
      final catalogById = await _productCatalogById();
      return rows.map((row) {
        final productId = '${row['productId'] ?? ''}';
        final catalog = catalogById[productId];
        return InventoryItem.fromJson({
          ...row,
          'name': catalog?['name'] ?? row['name'] ?? productId,
          'sku': catalog?['sku'] ?? row['sku'],
          'isLowStock': true,
        });
      }).toList();
    } on DioException catch (e) {
      throw _error(e, 'Failed to load low-stock alerts');
    }
  }

  Future<Map<String, Map<String, dynamic>>> _productCatalogById() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.products);
      final map = <String, Map<String, dynamic>>{};
      for (final item in parseObjectList(response.data)) {
        final id = '${item['id'] ?? ''}';
        if (id.isNotEmpty) map[id] = item;
      }
      return map;
    } on DioException {
      return const {};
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

final managerRepositoryProvider = Provider<ManagerRepository>((ref) {
  return ManagerRepository(ref.watch(dioProvider));
});

final managerStoreIdProvider = Provider<String?>((ref) {
  return ref.watch(authControllerProvider).user?.storeId;
});

final managerOrdersProvider =
    FutureProvider.autoDispose.family<List<Order>, String?>((ref, status) {
  final storeId = ref.watch(managerStoreIdProvider);
  if (storeId == null || storeId.isEmpty) {
    throw const ApiException(message: 'Manager store mapping is missing');
  }
  return ref.watch(managerRepositoryProvider).fetchOrders(
        storeId: storeId,
        status: status,
      );
});

final managerOrderDetailProvider =
    FutureProvider.autoDispose.family<Order, String>((ref, orderId) {
  return ref.watch(managerRepositoryProvider).fetchOrder(orderId);
});

final managerInventoryProvider =
    FutureProvider.autoDispose<List<InventoryItem>>((ref) {
  final storeId = ref.watch(managerStoreIdProvider);
  if (storeId == null || storeId.isEmpty) {
    throw const ApiException(message: 'Manager store mapping is missing');
  }
  return ref.watch(managerRepositoryProvider).fetchInventory(storeId);
});

final managerAlertsProvider =
    FutureProvider.autoDispose<List<InventoryItem>>((ref) {
  final storeId = ref.watch(managerStoreIdProvider);
  if (storeId == null || storeId.isEmpty) {
    throw const ApiException(message: 'Manager store mapping is missing');
  }
  return ref.watch(managerRepositoryProvider).fetchAlerts(storeId);
});

final managerRidersProvider = FutureProvider.autoDispose<List<AppUser>>((ref) {
  final storeId = ref.watch(managerStoreIdProvider);
  if (storeId == null || storeId.isEmpty) {
    throw const ApiException(message: 'Manager store mapping is missing');
  }
  return ref.watch(managerRepositoryProvider).fetchStoreRiders(storeId);
});
