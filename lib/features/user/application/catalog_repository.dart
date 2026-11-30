import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/dio_error_mapper.dart';
import '../../../shared/models/category.dart';
import '../../../shared/models/product.dart';
import '../../../shared/models/store.dart';

class CatalogRepository {
  CatalogRepository(this._dio);

  final Dio _dio;

  Future<List<Store>> fetchStores() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.stores);
      return parseObjectList(response.data)
          .map(Store.fromJson)
          .where((store) => store.active)
          .toList();
    } on DioException catch (e) {
      throw mapDioError(e, fallback: 'Failed to load stores');
    }
  }

  Future<List<Category>> fetchCategories() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.categories);
      return parseObjectList(response.data)
          .where((json) => json['active'] != false)
          .map(Category.fromJson)
          .toList();
    } on DioException catch (e) {
      throw mapDioError(e, fallback: 'Failed to load categories');
    }
  }

  /// Live Inventory `/products` is catalog-only (basePrice, no stock).
  /// Merge with `/inventory?storeId=` so customers see sellable priced stock
  /// and can filter by category.
  Future<List<Product>> fetchProducts({
    required String storeId,
    String? categoryId,
    String? query,
  }) async {
    try {
      final catalogResponse = await _dio.get<dynamic>(ApiEndpoints.products);
      final inventoryResponse = await _dio.get<dynamic>(
        ApiEndpoints.inventory,
        queryParameters: {'storeId': storeId},
      );

      final catalog = parseObjectList(catalogResponse.data);
      final stockByProduct = <String, Map<String, dynamic>>{};
      for (final row in parseObjectList(inventoryResponse.data)) {
        final productId = '${row['productId'] ?? ''}';
        if (productId.isEmpty) continue;
        // Only keep rows for the requested store when the API returns mixed.
        final rowStoreId = '${row['storeId'] ?? storeId}';
        if (rowStoreId != storeId) continue;
        stockByProduct[productId] = row;
      }

      final q = query?.trim().toLowerCase() ?? '';
      final products = <Product>[];
      for (final item in catalog) {
        if (item['active'] == false) continue;
        final id = '${item['id'] ?? ''}';
        final stock = stockByProduct[id];
        // Only sell products that exist in this store's inventory.
        if (stock == null) continue;

        final category =
            '${item['categoryId'] ?? item['category_id'] ?? ''}';
        if (categoryId != null &&
            categoryId.isNotEmpty &&
            category != categoryId) {
          continue;
        }

        final name = '${item['name'] ?? ''}';
        final sku = '${item['sku'] ?? ''}';
        if (q.isNotEmpty &&
            !name.toLowerCase().contains(q) &&
            !sku.toLowerCase().contains(q)) {
          continue;
        }

        final available = (stock['available'] as num?)?.toInt() ??
            (() {
              final onHand = (stock['onHand'] as num?)?.toInt() ?? 0;
              final reserved = (stock['reserved'] as num?)?.toInt() ?? 0;
              return (onHand - reserved).clamp(0, onHand);
            })();
        final price = (stock['price'] as num?)?.toDouble() ??
            (item['basePrice'] as num?)?.toDouble() ??
            (item['base_price'] as num?)?.toDouble() ??
            0;

        products.add(
          Product.fromJson({
            ...item,
            'price': price,
            'stockQty': available,
            'available': available,
            'inStock': available > 0,
          }),
        );
      }

      products.sort((a, b) => a.name.compareTo(b.name));
      return products;
    } on DioException catch (e) {
      throw mapDioError(e, fallback: 'Failed to load products');
    }
  }

  Future<Product> fetchProduct({
    required String productId,
    required String storeId,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.product(productId),
      );
      final item = Map<String, dynamic>.from(response.data ?? const {});

      Map<String, dynamic>? stock;
      try {
        final inventoryResponse = await _dio.get<dynamic>(
          ApiEndpoints.inventory,
          queryParameters: {'storeId': storeId},
        );
        for (final row in parseObjectList(inventoryResponse.data)) {
          if ('${row['productId']}' == productId &&
              '${row['storeId'] ?? storeId}' == storeId) {
            stock = row;
            break;
          }
        }
      } on DioException {
        // Fall back to catalog-only fields.
      }

      if (stock != null) {
        final available = (stock['available'] as num?)?.toInt() ?? 0;
        item['price'] = stock['price'] ?? item['basePrice'] ?? item['price'];
        item['stockQty'] = available;
        item['available'] = available;
        item['inStock'] = available > 0;
      } else {
        item['price'] = item['price'] ?? item['basePrice'] ?? 0;
        item['stockQty'] = item['stockQty'] ?? 0;
        item['inStock'] = item['inStock'] ?? false;
      }

      return Product.fromJson(item);
    } on DioException catch (e) {
      throw mapDioError(e, fallback: 'Failed to load product');
    }
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepository(ref.watch(dioProvider));
});

final storesProvider = FutureProvider.autoDispose<List<Store>>((ref) {
  return ref.watch(catalogRepositoryProvider).fetchStores();
});

final categoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) {
  return ref.watch(catalogRepositoryProvider).fetchCategories();
});

final productsProvider = FutureProvider.autoDispose
    .family<List<Product>, ({String storeId, String? categoryId, String? query})>(
  (ref, args) {
    return ref.watch(catalogRepositoryProvider).fetchProducts(
          storeId: args.storeId,
          categoryId: args.categoryId,
          query: args.query,
        );
  },
);

final productDetailProvider = FutureProvider.autoDispose
    .family<Product, ({String productId, String storeId})>((ref, args) {
  return ref.watch(catalogRepositoryProvider).fetchProduct(
        productId: args.productId,
        storeId: args.storeId,
      );
});
