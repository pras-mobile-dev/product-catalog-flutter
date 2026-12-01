import '../entities/paginated_products.dart';
import '../entities/product.dart';

/// The contract the domain and presentation layers see. The implementation
/// lives in data/repositories/product_repository_impl.dart.
abstract interface class ProductRepository {
  Future<PaginatedProducts> getProducts({required int limit, required int skip});

  Future<PaginatedProducts> searchProducts({
    required String query,
    required int limit,
    required int skip,
  });

  Future<Product> getProductById(int id);

  Future<Product> createProduct(Product product);

  Future<Product> updateProduct(Product product);

  Future<void> deleteProduct(int id);
}
