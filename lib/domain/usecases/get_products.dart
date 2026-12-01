import '../entities/paginated_products.dart';
import '../repositories/product_repository.dart';

/// Fetch a page of products.
class GetProducts {
  const GetProducts(this._repository);

  final ProductRepository _repository;

  Future<PaginatedProducts> call({required int limit, required int skip}) {
    return _repository.getProducts(limit: limit, skip: skip);
  }
}
