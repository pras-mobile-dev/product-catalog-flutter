import '../entities/paginated_products.dart';
import '../repositories/product_repository.dart';

/// Search products by keyword.
class SearchProducts {
  const SearchProducts(this._repository);

  final ProductRepository _repository;

  Future<PaginatedProducts> call({
    required String query,
    required int limit,
    required int skip,
  }) {
    return _repository.searchProducts(query: query, limit: limit, skip: skip);
  }
}
