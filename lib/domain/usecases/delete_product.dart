import '../repositories/product_repository.dart';

/// Delete a product.
class DeleteProduct {
  const DeleteProduct(this._repository);

  final ProductRepository _repository;

  Future<void> call(int id) => _repository.deleteProduct(id);
}
