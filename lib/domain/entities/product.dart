/// A pure entity. Knows nothing about JSON, HTTP, or Flutter. JSON mapping
/// lives in data/models/product_model.dart.
class Product {
  const Product({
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

  /// A copy with some fields replaced.
  Product copyWith({
    int? id,
    String? title,
    String? description,
    String? category,
    double? price,
    int? stock,
    double? rating,
    String? thumbnail,
    String? brand,
  }) {
    return Product(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      rating: rating ?? this.rating,
      thumbnail: thumbnail ?? this.thumbnail,
      brand: brand ?? this.brand,
    );
  }

  /// Derived from stock rather than the API's availabilityStatus field, so it
  /// stays correct after stock is edited through the form.
  bool get isInStock => stock > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Product &&
          other.id == id &&
          other.title == title &&
          other.description == description &&
          other.category == category &&
          other.price == price &&
          other.stock == stock &&
          other.rating == rating &&
          other.thumbnail == thumbnail &&
          other.brand == brand;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        description,
        category,
        price,
        stock,
        rating,
        thumbnail,
        brand,
      );
}
