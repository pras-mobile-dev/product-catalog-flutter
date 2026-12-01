import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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
import 'package:product_catalog/presentation/screens/product_list_screen.dart';
import 'package:product_catalog/presentation/widgets/shimmer_box.dart';
import 'package:product_catalog/presentation/widgets/state_views.dart';

/// Repository that can be driven to exercise each UI state.
class ControllableRepository implements ProductRepository {
  ControllableRepository({this.total = 30});

  final int total;
  bool shouldFail = false;

  /// When set, getProducts waits on this before responding. Used to observe
  /// the loading state, which otherwise passes too quickly to catch.
  Completer<void>? gate;

  @override
  Future<PaginatedProducts> getProducts({
    required int limit,
    required int skip,
  }) async {
    if (gate != null) await gate!.future;
    if (shouldFail) throw const NetworkException();
    final items = List.generate(limit, (i) {
      final id = skip + i + 1;
      if (id > total) return null;
      return Product(
        id: id,
        title: 'Produk $id',
        description: 'Deskripsi $id',
        category: 'kategori',
        price: 10.0 * id,
        stock: 5,
        rating: 4.0,
        thumbnail: '',
      );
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
    return PaginatedProducts(
      items: const [],
      total: 0,
      skip: skip,
      limit: limit,
    );
  }

  @override
  Future<Product> getProductById(int id) async => throw UnimplementedError();

  @override
  Future<Product> createProduct(Product product) async => product;

  @override
  Future<Product> updateProduct(Product product) async => product;

  @override
  Future<void> deleteProduct(int id) async {}
}

/// The shimmer animates forever, so pumpAndSettle never completes. Use a
/// fixed number of pumps instead.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

Widget _wrap(ProductListProvider provider) {
  return ChangeNotifierProvider<ProductListProvider>.value(
    value: provider,
    child: const MaterialApp(home: ProductListScreen()),
  );
}

ProductListProvider _provider(ControllableRepository repo) {
  return ProductListProvider(
    getProducts: GetProducts(repo),
    searchProducts: SearchProducts(repo),
    createProduct: CreateProduct(repo),
    updateProduct: UpdateProduct(repo),
    deleteProduct: DeleteProduct(repo),
  );
}

void main() {
  testWidgets('shows the skeleton while loading', (tester) async {
    final repo = ControllableRepository()..gate = Completer<void>();
    final provider = _provider(repo);

    await tester.pumpWidget(_wrap(provider));
    // The first frame triggers ensureLoaded via postFrameCallback. The
    // response is held by the gate so the loading state can be observed.
    await tester.pump();
    await tester.pump();

    expect(provider.status, ListStatus.loading);
    expect(find.byType(ProductListSkeleton), findsOneWidget);
    expect(find.byType(ShimmerBox), findsWidgets);

    // Release the gate so the test finishes cleanly.
    repo.gate!.complete();
    await _settle(tester);
    expect(find.byType(ProductListSkeleton), findsNothing);
  });

  testWidgets('renders the product list once data arrives', (tester) async {
    final provider = _provider(ControllableRepository());

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    expect(find.text('Produk 1'), findsOneWidget);
    expect(find.byType(ProductListSkeleton), findsNothing);
  });

  testWidgets('shows the error view on failure and retries', (tester) async {
    final repo = ControllableRepository()..shouldFail = true;
    final provider = _provider(repo);

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    // Error view tampil dengan tombol coba lagi.
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('Failed to load data'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    // Perbaiki kondisi, lalu tekan tombol retry.
    repo.shouldFail = false;
    await tester.tap(find.text('Try again'));
    await _settle(tester);

    expect(find.byType(ErrorView), findsNothing);
    expect(find.text('Produk 1'), findsOneWidget);
  });

  testWidgets('shows the empty view when there is no data', (tester) async {
    final provider = _provider(ControllableRepository(total: 0));

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text('No products yet'), findsOneWidget);
  });

  testWidgets('the back-to-top button is hidden before scrolling', (
    tester,
  ) async {
    final provider = _provider(ControllableRepository());

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    final button = tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byIcon(Icons.arrow_upward_rounded),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(button.opacity, 0);
  });

  testWidgets('the back-to-top button appears after scrolling down', (
    tester,
  ) async {
    final provider = _provider(ControllableRepository(total: 200));

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    // Hidden via opacity before scrolling.
    var button = tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byIcon(Icons.arrow_upward_rounded),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(button.opacity, 0);

    await tester.drag(find.byType(ListView), const Offset(0, -800));
    await _settle(tester);

    // Visible once scrolled past the threshold.
    button = tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byIcon(Icons.arrow_upward_rounded),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(button.opacity, 1);
  });

  testWidgets('the search field keeps every typed character', (tester) async {
    final provider = _provider(ControllableRepository());

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    await tester.tap(find.byType(TextField));
    await tester.pump();

    final controller = tester
        .widget<TextField>(find.byType(TextField))
        .controller!;

    // Type the way a real keyboard does: append one character at a time and
    // let the debounce elapse in between. Also assert focus is retained, since
    // losing it after the first keystroke is what limited input to one letter.
    for (final ch in 'apple'.split('')) {
      tester.testTextInput.enterText(controller.text + ch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
        isTrue,
        reason: 'focus must survive the rebuild triggered by typing "$ch"',
      );
    }

    expect(controller.text, 'apple');
    expect(provider.query, 'apple');
  });

  testWidgets('the clear button only appears once text is entered', (
    tester,
  ) async {
    final provider = _provider(ControllableRepository());

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    // The suffix slot is always present; it is just not interactive yet.
    final before = tester.widget<IgnorePointer>(
      find
          .ancestor(
            of: find.byIcon(Icons.close_rounded),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(before.ignoring, isTrue);

    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump(const Duration(milliseconds: 200));

    final after = tester.widget<IgnorePointer>(
      find
          .ancestor(
            of: find.byIcon(Icons.close_rounded),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(after.ignoring, isFalse);
  });

  testWidgets('pull to refresh reloads the data', (tester) async {
    final provider = _provider(ControllableRepository());

    await tester.pumpWidget(_wrap(provider));
    await _settle(tester);

    expect(find.text('Produk 1'), findsOneWidget);

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await _settle(tester);

    expect(find.text('Produk 1'), findsOneWidget);
  });
}
