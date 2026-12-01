import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:product_catalog/data/datasources/product_local_data_source.dart';
import 'package:product_catalog/data/datasources/product_remote_data_source.dart';
import 'package:product_catalog/data/repositories/product_repository_impl.dart';
import 'package:product_catalog/domain/entities/paginated_products.dart';
import 'package:product_catalog/domain/entities/product.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubRemoteDataSource extends ProductRemoteDataSource {
  _StubRemoteDataSource() : super(client: http.Client());

  @override
  Future<PaginatedProducts> fetchProducts({
    int limit = 20,
    int skip = 0,
  }) async {
    return PaginatedProducts(
      items: [
        Product(
          id: 1,
          title: 'Remote Item',
          description: 'From server',
          category: 'electronics',
          price: 100,
          rating: 4.5,
          stock: 10,
          thumbnail: '',
        ),
      ],
      total: 1,
      skip: skip,
      limit: limit,
    );
  }

  @override
  Future<PaginatedProducts> searchProducts({
    required String query,
    int limit = 20,
    int skip = 0,
  }) async {
    return PaginatedProducts(items: const [], total: 0, skip: skip, limit: limit);
  }

  @override
  Future<Product> addProduct(Product product) async =>
      product.copyWith(id: 201);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('getProducts includes locally created products on first page', () async {
    final repo = ProductRepositoryImpl(
      remoteDataSource: _StubRemoteDataSource(),
      localDataSource: ProductLocalDataSource(),
    );

    await repo.createProduct(
      const Product(
        id: 0,
        title: 'Local New Item',
        description: 'Created locally',
        category: 'books',
        price: 50,
        rating: 4.5,
        stock: 5,
        thumbnail: '',
      ),
    );

    final firstPage = await repo.getProducts(limit: 20, skip: 0);
    expect(firstPage.items.map((p) => p.title), ['Local New Item', 'Remote Item']);
    expect(firstPage.total, 2);

    // Subsequent pages should not duplicate created items.
    final secondPage = await repo.getProducts(limit: 20, skip: 20);
    expect(secondPage.items.map((p) => p.title), ['Remote Item']);
  });

  test('searchProducts includes matching locally created products on first page',
      () async {
    final repo = ProductRepositoryImpl(
      remoteDataSource: _StubRemoteDataSource(),
      localDataSource: ProductLocalDataSource(),
    );

    await repo.createProduct(
      const Product(
        id: 0,
        title: 'Mechanical Keyboard',
        description: 'Tactile switches',
        category: 'electronics',
        price: 120,
        rating: 4.5,
        stock: 3,
        thumbnail: '',
      ),
    );

    final match = await repo.searchProducts(query: 'keyboard', limit: 20, skip: 0);
    expect(match.items.map((p) => p.title), ['Mechanical Keyboard']);

    final noMatch = await repo.searchProducts(query: 'phone', limit: 20, skip: 0);
    expect(noMatch.items, isEmpty);
  });
}
