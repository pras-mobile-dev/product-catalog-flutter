import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:product_catalog/core/error/app_exception.dart';
import 'package:product_catalog/domain/entities/paginated_products.dart';
import 'package:product_catalog/domain/entities/product.dart';
import 'package:product_catalog/domain/repositories/product_repository.dart';
import 'package:product_catalog/domain/usecases/create_product.dart';
import 'package:product_catalog/domain/usecases/delete_product.dart';
import 'package:product_catalog/domain/usecases/get_products.dart';
import 'package:product_catalog/domain/usecases/search_products.dart';
import 'package:product_catalog/domain/usecases/update_product.dart';
import 'package:product_catalog/presentation/providers/product_list_provider.dart';

/// Repository palsu, menggantikan implementasi nyata supaya pengujian
/// provider tidak menyentuh jaringan atau penyimpanan.
class FakeProductRepository implements ProductRepository {
  FakeProductRepository({this.total = 50});

  final int total;
  bool shouldFail = false;
  int fetchCallCount = 0;
  int searchCallCount = 0;

  /// When set, getProducts waits on this before responding. Used to observe
  /// in-flight states, which otherwise resolve too fast to catch.
  Completer<void>? gate;

  final List<Product> _created = [];
  final Set<int> _deleted = {};

  @override
  Future<PaginatedProducts> getProducts({
    required int limit,
    required int skip,
  }) async {
    fetchCallCount++;
    if (gate != null) await gate!.future;
    if (shouldFail) throw const NetworkException();

    final items = List.generate(limit, (i) {
      final id = skip + i + 1;
      if (id > total) return null;
      return _product(id);
    }).whereType<Product>().toList();

    return PaginatedProducts(
      items: items,
      total: total,
      skip: skip,
      limit: limit,
    );
  }

  @override
  Future<PaginatedProducts> searchProducts({
    required String query,
    required int limit,
    required int skip,
  }) async {
    if (shouldFail) throw const NetworkException();
    searchCallCount++;
    // Mirror the real API: a literal substring match across the whole record,
    // including description. That breadth is what matchReason() explains.
    final all = List.generate(total, (i) => _product(i + 1));
    final needle = query.toLowerCase();
    final matched = all.where((p) {
      return p.title.toLowerCase().contains(needle) ||
          p.category.toLowerCase().contains(needle) ||
          p.description.toLowerCase().contains(needle) ||
          (p.brand?.toLowerCase().contains(needle) ?? false);
    }).toList();
    final slice = matched.skip(skip).take(limit).toList();
    return PaginatedProducts(
      items: slice,
      total: matched.length,
      skip: skip,
      limit: limit,
    );
  }

  @override
  Future<Product> getProductById(int id) async => _product(id);

  @override
  Future<Product> createProduct(Product product) async {
    final created = product.copyWith(id: 9000 + _created.length);
    _created.add(created);
    return created;
  }

  @override
  Future<Product> updateProduct(Product product) async => product;

  @override
  Future<void> deleteProduct(int id) async {
    if (shouldFail) throw const NetworkException();
    _deleted.add(id);
  }

  Product _product(int id) => Product(
        id: id,
        title: 'Produk $id',
        description: 'Deskripsi $id',
        category: 'kategori',
        price: 10.0 * id,
        stock: 5,
        rating: 4.0,
        thumbnail: '',
      );
}

ProductListProvider _buildProvider(FakeProductRepository repo) {
  return ProductListProvider(
    getProducts: GetProducts(repo),
    searchProducts: SearchProducts(repo),
    createProduct: CreateProduct(repo),
    updateProduct: UpdateProduct(repo),
    deleteProduct: DeleteProduct(repo),
  );
}

void main() {
  group('ProductListProvider: pemuatan awal', () {
    test('memuat halaman pertama dan berstatus loaded', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);

      await provider.loadInitial();

      expect(provider.status, ListStatus.loaded);
      expect(provider.products, hasLength(20));
      expect(provider.hasMore, isTrue);
      expect(provider.total, 50);
    });

    test('berstatus error saat repository gagal', () async {
      final repo = FakeProductRepository()..shouldFail = true;
      final provider = _buildProvider(repo);

      await provider.loadInitial();

      expect(provider.status, ListStatus.error);
      expect(provider.errorMessage, isNotNull);
      expect(provider.products, isEmpty);
    });

    test('berstatus empty saat tidak ada data', () async {
      final repo = FakeProductRepository(total: 0);
      final provider = _buildProvider(repo);

      await provider.loadInitial();

      expect(provider.status, ListStatus.empty);
    });
  });

  group('ProductListProvider: infinite scroll', () {
    test('loadMore menambah data ke list yang sudah ada', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      expect(provider.products, hasLength(20));

      await provider.loadMore();
      expect(provider.products, hasLength(40));
      expect(provider.hasMore, isTrue);

      await provider.loadMore();
      expect(provider.products, hasLength(50));
      expect(provider.hasMore, isFalse);
    });

    test('loadMore tidak jalan saat sudah tidak ada data lagi', () async {
      final repo = FakeProductRepository(total: 5);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      expect(provider.hasMore, isFalse);

      final countBefore = repo.fetchCallCount;
      await provider.loadMore();
      expect(repo.fetchCallCount, countBefore);
    });

    test('gagal loadMore tidak menghapus data yang sudah tampil', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      final loadedCount = provider.products.length;

      repo.shouldFail = true;
      await provider.loadMore();

      expect(provider.products, hasLength(loadedCount));
      expect(provider.status, ListStatus.loaded);
      expect(provider.errorMessage, isNotNull);
    });
  });

  group('ProductListProvider: search', () {
    test('search delegates to the API and reports the match total', () async {
      final repo = FakeProductRepository(total: 30);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('Produk 1');

      expect(provider.query, 'Produk 1');
      expect(provider.isSearching, isTrue);
      expect(repo.searchCallCount, 1);
      // 11 matches in the fake: "Produk 1", "Produk 10".."Produk 19".
      expect(provider.total, 11);
      expect(provider.products, hasLength(11));
    });

    test('search results paginate when there are more matches', () async {
      final repo = FakeProductRepository(total: 200);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('Produk');

      // 200 matches, page size 20.
      expect(provider.total, 200);
      expect(provider.products, hasLength(20));
      expect(provider.hasMore, isTrue);

      await provider.loadMore();
      expect(provider.products, hasLength(40));
    });

    test('clearSearch restores the unfiltered list', () async {
      final repo = FakeProductRepository(total: 30);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('Produk 1');
      expect(provider.products.length, lessThan(20));

      await provider.clearSearch();
      expect(provider.query, isEmpty);
      expect(provider.isSearching, isFalse);
      expect(provider.products, hasLength(20));
    });

    test('a whitespace-only query is treated as no search', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('   ');

      expect(provider.isSearching, isFalse);
      expect(provider.products, hasLength(20));
    });

    test('a query with no matches reports empty', () async {
      final repo = FakeProductRepository(total: 30);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('zzzzz');

      expect(provider.products, isEmpty);
      expect(provider.status, ListStatus.empty);
      expect(provider.total, 0);
    });

    test('exact query "loading" forces loading state without hitting API',
        () async {
      final repo = FakeProductRepository(total: 10);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('loading');

      expect(provider.status, ListStatus.loading);
      expect(provider.query, 'loading');
    });

    test('exact query "empty" forces empty state and clearing restores list',
        () async {
      final repo = FakeProductRepository(total: 10);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('empty');

      expect(provider.status, ListStatus.empty);
      expect(provider.products, isEmpty);
      expect(provider.total, 0);

      await provider.clearSearch();
      expect(provider.status, ListStatus.loaded);
      expect(provider.products, hasLength(10));
    });

    test('exact query "error" forces error state and clearing restores list',
        () async {
      final repo = FakeProductRepository(total: 10);
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.search('error');

      expect(provider.status, ListStatus.error);
      expect(provider.products, isEmpty);
      expect(provider.errorMessage, isNotNull);

      await provider.clearSearch();
      expect(provider.status, ListStatus.loaded);
      expect(provider.products, hasLength(10));
      expect(provider.errorMessage, isNull);
    });
  });

  group('ProductListProvider: matchReason', () {
    test('returns null when there is no active query', () async {
      final repo = FakeProductRepository(total: 5);
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      expect(provider.matchReason(provider.products.first), isNull);
    });

    test('returns null when the title itself contains the query', () async {
      final repo = FakeProductRepository(total: 5);
      final provider = _buildProvider(repo);
      await provider.loadInitial();
      await provider.search('Produk 1');

      // "Produk 1" contains the query, so no explanation is needed.
      final match = provider.products.firstWhere((p) => p.title == 'Produk 1');
      expect(provider.matchReason(match), isNull);
    });

    test('explains a category match', () async {
      final repo = FakeProductRepository(total: 5);
      final provider = _buildProvider(repo);
      await provider.loadInitial();
      await provider.search('kategori');

      final reason = provider.matchReason(provider.products.first);
      expect(reason, contains('category'));
    });

    test('explains a description-only match', () async {
      final repo = FakeProductRepository(total: 5);
      final provider = _buildProvider(repo);
      await provider.loadInitial();
      // "Deskripsi" only appears in the description field.
      await provider.search('Deskripsi');

      final reason = provider.matchReason(provider.products.first);
      expect(reason, contains('description'));
    });
  });

  group('ProductListProvider: CRUD', () {
    test('addProduct menambahkan ke posisi teratas', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      final newProduct = Product(
        id: 0,
        title: 'Produk Baru',
        description: 'Deskripsi baru',
        category: 'kategori',
        price: 100,
        stock: 1,
        rating: 0,
        thumbnail: '',
      );

      final success = await provider.addProduct(newProduct);

      expect(success, isTrue);
      expect(provider.products.first.title, 'Produk Baru');
      expect(provider.products, hasLength(21));
    });

    test('editProduct mengganti produk di list', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      final target = provider.products.first;
      final edited = target.copyWith(title: 'Judul Baru');

      final success = await provider.editProduct(edited);

      expect(success, isTrue);
      expect(provider.products.first.title, 'Judul Baru');
      expect(provider.products, hasLength(20));
    });

    test('removeProduct menghapus dari list', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      final targetId = provider.products.first.id;
      final success = await provider.removeProduct(targetId);

      expect(success, isTrue);
      expect(provider.products.any((p) => p.id == targetId), isFalse);
      expect(provider.products, hasLength(19));
    });

    test('removeProduct mengembalikan data bila gagal', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      final targetId = provider.products.first.id;
      final countBefore = provider.products.length;

      // Buat delete gagal.
      repo.shouldFail = true;
      final success = await provider.removeProduct(targetId);

      expect(success, isFalse);
      expect(provider.products, hasLength(countBefore));
      expect(provider.products.any((p) => p.id == targetId), isTrue);
    });
  });

  group('ProductListProvider: refresh', () {
    test('refresh memuat ulang dari halaman pertama', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);

      await provider.loadInitial();
      await provider.loadMore();
      expect(provider.products, hasLength(40));

      await provider.refresh();

      expect(provider.products, hasLength(20));
      expect(provider.isRefreshing, isFalse);
    });

    test('does not show the skeleton while refreshing', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      // Hold the response so the in-flight state can be inspected.
      repo.gate = Completer<void>();
      final future = provider.refresh();
      await Future<void>.delayed(Duration.zero);

      // The list stays visible; RefreshIndicator draws its own spinner.
      expect(provider.status, isNot(ListStatus.loading));
      expect(provider.isRefreshing, isTrue);
      expect(provider.products, isNotEmpty);

      repo.gate!.complete();
      await future;
      expect(provider.isRefreshing, isFalse);
    });

    test('a failed refresh keeps the data already on screen', () async {
      final repo = FakeProductRepository();
      final provider = _buildProvider(repo);
      await provider.loadInitial();

      final before = provider.products.length;
      expect(before, greaterThan(0));

      repo.shouldFail = true;
      await provider.refresh();

      // Regression: a failed refresh used to wipe the list and show a full
      // error screen, losing data the user was already reading.
      expect(provider.products, hasLength(before));
      expect(provider.status, ListStatus.loaded);
      expect(provider.errorMessage, isNotNull);
    });

    test('a failed first load still shows the error screen', () async {
      final repo = FakeProductRepository()..shouldFail = true;
      final provider = _buildProvider(repo);

      await provider.loadInitial();

      // Nothing on screen to preserve, so the error view is correct here.
      expect(provider.status, ListStatus.error);
      expect(provider.products, isEmpty);
    });
  });
}
