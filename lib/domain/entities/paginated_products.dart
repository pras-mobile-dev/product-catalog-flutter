import '../entities/product.dart';

/// One page of paginated results.
class PaginatedProducts {
  const PaginatedProducts({
    required this.items,
    required this.total,
    required this.skip,
    required this.limit,
  });

  final List<Product> items;
  final int total;
  final int skip;
  final int limit;

  /// The skip value for the next page.
  int get nextSkip => skip + items.length;

  /// Whether any items remain unfetched.
  bool get hasMore => nextSkip < total;
}
