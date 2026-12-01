import '../../domain/entities/product.dart';

/// The API's JSON shape. Kept apart from the entity so contract changes do
/// not ripple through the rest of the app.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.price,
    required this.stock,
    required this.rating,
    required this.thumbnail,
    this.brand,
  });

  final int id;
  final String title;
  final String description;
  final String category;
  final double price;
  final int stock;
  final double rating;
  final String thumbnail;
  final String? brand;

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: _asInt(json['id']),
      title: _asString(json['title']),
      description: _asString(json['description']),
      category: _asString(json['category']),
      price: _asDouble(json['price']),
      stock: _asInt(json['stock']),
      rating: _asDouble(json['rating']),
      thumbnail: _asString(json['thumbnail']),
      brand: json['brand'] == null ? null : _asString(json['brand']),
    );
  }

  /// Payload for POST/PUT. Only fields the user can write.
  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'category': category,
      'price': price,
      'stock': stock,
      if (brand != null) 'brand': brand,
    };
  }

  /// For local storage. Must be complete so it round-trips intact.
  Map<String, dynamic> toJsonWithId() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'price': price,
      'stock': stock,
      'rating': rating,
      'thumbnail': thumbnail,
      if (brand != null) 'brand': brand,
    };
  }

  Product toEntity() {
    return Product(
      id: id,
      title: title,
      description: description,
      category: category,
      price: price,
      stock: stock,
      rating: rating,
      thumbnail: thumbnail,
      brand: brand,
    );
  }

  factory ProductModel.fromEntity(Product product) {
    return ProductModel(
      id: product.id,
      title: product.title,
      description: product.description,
      category: product.category,
      price: product.price,
      stock: product.stock,
      rating: product.rating,
      thumbnail: product.thumbnail,
      brand: product.brand,
    );
  }

  // Public APIs sometimes send a different type than documented, so these
  // conversions are tolerant.

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static double _asDouble(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static String _asString(Object? value) => value?.toString() ?? '';
}
