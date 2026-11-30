import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/cart.dart';
import '../../auth/application/auth_controller.dart';
import 'selected_store_controller.dart';

class CartRepository {
  CartRepository(this._dio);

  final Dio _dio;

  Future<Cart> fetchCart({String? storeId}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.cart);
      return Cart.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      // No active cart yet — treat as empty so catalogue Add works.
      if (e.response?.statusCode == 404 || e.response?.statusCode == 400) {
        return Cart.empty(storeId: storeId);
      }
      throw _error(e, 'Failed to load cart');
    }
  }

  Future<Cart> ensureCart({
    required String userId,
    required String storeId,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.cart,
        data: {
          'userId': userId,
          'storeId': storeId,
        },
      );
      // Create endpoint may return a slim cart — reload full view.
      if (response.data != null && response.data!['items'] is List) {
        return Cart.fromJson(response.data!);
      }
      return await fetchCart(storeId: storeId);
    } on DioException catch (e) {
      throw _error(e, 'Failed to create cart');
    }
  }

  Future<Cart> addItem({
    required String productId,
    required String storeId,
    required String userId,
    String? productName,
    double? unitPrice,
    int quantity = 1,
  }) async {
    try {
      await ensureCart(userId: userId, storeId: storeId);
      await _dio.post<dynamic>(
        ApiEndpoints.cartItems,
        data: {
          'productId': productId,
          'productName': productName ?? 'Product',
          'quantity': quantity,
          'unitPrice': unitPrice ?? 1,
        },
      );
      return await fetchCart(storeId: storeId);
    } on DioException catch (e) {
      throw _error(e, 'Failed to add item');
    }
  }

  /// Live Order API updates by [productId] (path), not cart-item id.
  Future<Cart> updateItem({
    required String productId,
    required int quantity,
    String? storeId,
  }) async {
    try {
      if (quantity <= 0) {
        return await removeItem(productId: productId, storeId: storeId);
      }
      await _dio.put<dynamic>(
        ApiEndpoints.cartItem(productId),
        queryParameters: {'quantity': quantity},
        data: {'quantity': quantity},
      );
      return await fetchCart(storeId: storeId);
    } on DioException catch (e) {
      throw _error(e, 'Failed to update cart item');
    }
  }

  Future<Cart> removeItem({
    required String productId,
    String? storeId,
  }) async {
    try {
      await _dio.delete<dynamic>(ApiEndpoints.cartItem(productId));
      return await fetchCart(storeId: storeId);
    } on DioException catch (e) {
      throw _error(e, 'Failed to remove cart item');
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

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  return CartRepository(ref.watch(dioProvider));
});

final cartProvider = FutureProvider.autoDispose<Cart>((ref) async {
  final auth = ref.watch(authControllerProvider);
  final storeId = ref.watch(selectedStoreProvider)?.id;
  if (auth.user == null) return Cart.empty(storeId: storeId);
  return ref.watch(cartRepositoryProvider).fetchCart(storeId: storeId);
});
