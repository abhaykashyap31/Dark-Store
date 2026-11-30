class Product {
  const Product({
    required this.id,
    required this.sku,
    required this.name,
    required this.categoryId,
    required this.price,
    required this.currency,
    required this.inStock,
    required this.stockQty,
    this.description,
    this.imageUrl,
    this.unit,
  });

  final String id;
  final String sku;
  final String name;
  final String categoryId;
  final double price;
  final String currency;
  final bool inStock;
  final int stockQty;
  final String? description;
  final String? imageUrl;
  final String? unit;

  factory Product.fromJson(Map<String, dynamic> json) {
    final available = (json['available'] as num?)?.toInt();
    final onHand = (json['onHand'] as num?)?.toInt() ??
        (json['quantityOnHand'] as num?)?.toInt();
    final reserved = (json['reserved'] as num?)?.toInt() ??
        (json['reservedQuantity'] as num?)?.toInt() ??
        0;
    final stockQty = (json['stockQty'] as num?)?.toInt() ??
        available ??
        (onHand == null ? 0 : (onHand - reserved).clamp(0, onHand));
    final inStock = json['inStock'] as bool? ?? stockQty > 0;
    final price = (json['price'] as num?)?.toDouble() ??
        (json['basePrice'] as num?)?.toDouble() ??
        (json['base_price'] as num?)?.toDouble() ??
        0;
    return Product(
      id: '${json['id'] ?? json['productId'] ?? ''}',
      sku: '${json['sku'] ?? ''}',
      name: '${json['name'] ?? ''}',
      categoryId: '${json['categoryId'] ?? json['category_id'] ?? ''}',
      price: price,
      currency: json['currency'] as String? ?? 'INR',
      inStock: inStock,
      stockQty: stockQty,
      description: json['description'] as String?,
      imageUrl: json['imageUrl'] as String? ?? json['image_url'] as String?,
      unit: json['unit'] as String?,
    );
  }

  Product copyWith({
    String? id,
    String? sku,
    String? name,
    String? categoryId,
    double? price,
    String? currency,
    bool? inStock,
    int? stockQty,
    String? description,
    String? imageUrl,
    String? unit,
  }) {
    return Product(
      id: id ?? this.id,
      sku: sku ?? this.sku,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      inStock: inStock ?? this.inStock,
      stockQty: stockQty ?? this.stockQty,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      unit: unit ?? this.unit,
    );
  }

  String get priceLabel => '₹${price.toStringAsFixed(price.truncateToDouble() == price ? 0 : 2)}';
}
