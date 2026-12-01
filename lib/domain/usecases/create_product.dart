import '../entities/product.dart';
import '../repositories/product_repository.dart';

/// Create a new product.
class CreateProduct {
  const CreateProduct(this._repository);

  final ProductRepository _repository;

  Future<Product> call(Product product) => _repository.createProduct(product);
}
