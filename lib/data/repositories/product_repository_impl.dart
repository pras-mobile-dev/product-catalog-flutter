import '../../domain/entities/paginated_products.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/product_repository.dart';
import '../datasources/product_local_data_source.dart';
import '../datasources/product_remote_data_source.dart';

/// Merges API data with local changes (created, edited, and deleted items).
/// This is what keeps CRUD feeling functional even though dummyjson persists
/// nothing.
class ProductRepositoryImpl implements ProductRepository {
  ProductRepositoryImpl({
    required ProductRemoteDataSource remoteDataSource,
    required ProductLocalDataSource localDataSource,
  })  : _remote = remoteDataSource,
        _local = localDataSource;

  final ProductRemoteDataSource _remote;
  final ProductLocalDataSource _local;

  @override
  Future<PaginatedProducts> getProducts({
    required int limit,
    required int skip,
  }) async {
    final page = await _remote.fetchProducts(limit: limit, skip: skip);
    return _applyLocalChanges(page, includeCreated: skip == 0);
  }

  @override
  Future<PaginatedProducts> searchProducts({
    required String query,
    required int limit,
    required int skip,
  }) async {
    final page = await _remote.searchProducts(
      query: query,
      limit: limit,
      skip: skip,
    );
    return _applyLocalChanges(
      page,
      includeCreated: skip == 0,
      query: query,
    );
  }

  @override
  Future<Product> getProductById(int id) async {
    // Locally created products do not exist on the server.
    final created = await _local.getCreatedProducts();
    final localMatch = created.where((p) => p.id == id).firstOrNull;
    if (localMatch != null) return localMatch;

    final updated = await _local.getUpdatedProducts();
    if (updated.containsKey(id)) return updated[id]!;

    return _remote.fetchProductById(id);
  }

  @override
  Future<Product> createProduct(Product product) async {
    Product result;
    try {
      result = await _remote.addProduct(product);
      // dummyjson returns a new id but sometimes omits other fields, so merge
      // the user's input back in.
      result = result.copyWith(
        title: product.title,
        description: product.description,
        category: product.category,
        price: product.price,
        stock: product.stock,
        brand: product.brand ?? result.brand,
        thumbnail:
            result.thumbnail.isEmpty ? product.thumbnail : result.thumbnail,
      );
    } on Object {
      // Offline: carry on with the user's data so the input is not lost.
      result = product;
    }

    await _local.saveCreatedProduct(result);
    return result;
  }

  @override
  Future<Product> updateProduct(Product product) async {
    try {
      await _remote.updateProduct(product);
    } on Object {
      // Perubahan tetap disimpan lokal.
    }

    final created = await _local.getCreatedProducts();
    if (created.any((p) => p.id == product.id)) {
      await _local.saveCreatedProduct(product);
    } else {
      await _local.saveUpdatedProduct(product);
    }
    return product;
  }

  @override
  Future<void> deleteProduct(int id) async {
    try {
      await _remote.deleteProduct(id);
    } on Object {
      // Still record the deletion locally so the UI stays consistent.
    }

    final created = await _local.getCreatedProducts();
    if (created.any((p) => p.id == id)) {
      await _local.removeCreatedProduct(id);
    } else {
      await _local.saveDeletedProductId(id);
    }
  }

  Future<PaginatedProducts> _applyLocalChanges(
    PaginatedProducts page, {
    required bool includeCreated,
    String? query,
  }) async {
    final deletedIds = await _local.getDeletedProductIds();
    final updatedMap = await _local.getUpdatedProducts();

    final merged = page.items
        .where((p) => !deletedIds.contains(p.id))
        .map((p) => updatedMap[p.id] ?? p)
        .toList();

    var extraCreated = const <Product>[];
    if (includeCreated) {
      final created = await _local.getCreatedProducts();
      final existingIds = merged.map((p) => p.id).toSet();
      final needle = query?.trim().toLowerCase() ?? '';

      // Newest created products are appended in local storage; reverse so the
      // most recently added item appears first, matching addProduct().
      extraCreated = created.reversed
          .where((p) => !deletedIds.contains(p.id) && !existingIds.contains(p.id))
          .where((p) {
            if (needle.isEmpty) return true;
            return p.title.toLowerCase().contains(needle) ||
                p.description.toLowerCase().contains(needle) ||
                p.category.toLowerCase().contains(needle) ||
                (p.brand?.toLowerCase().contains(needle) ?? false);
          })
          .toList();
    }

    return PaginatedProducts(
      items: [...extraCreated, ...merged],
      total: page.total + extraCreated.length,
      skip: page.skip,
      limit: page.limit,
    );
  }
}
