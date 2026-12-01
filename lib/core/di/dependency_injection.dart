import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/datasources/product_local_data_source.dart';
import '../../data/datasources/product_remote_data_source.dart';
import '../../data/repositories/product_repository_impl.dart';
import '../../domain/repositories/product_repository.dart';
import '../../domain/usecases/create_product.dart';
import '../../domain/usecases/delete_product.dart';
import '../../domain/usecases/get_products.dart';
import '../../domain/usecases/search_products.dart';
import '../../domain/usecases/update_product.dart';
import '../../presentation/providers/product_list_provider.dart';

/// Dependency wiring. The graph is small enough to assemble by hand rather
/// than pulling in a DI package.
List<SingleChildWidget> buildAppDependencies() {
  final remoteDataSource = ProductRemoteDataSource();
  final localDataSource = ProductLocalDataSource();

  final ProductRepository repository = ProductRepositoryImpl(
    remoteDataSource: remoteDataSource,
    localDataSource: localDataSource,
  );

  final getProducts = GetProducts(repository);
  final searchProducts = SearchProducts(repository);
  final createProduct = CreateProduct(repository);
  final updateProduct = UpdateProduct(repository);
  final deleteProduct = DeleteProduct(repository);

  return [
    Provider<ProductRepository>.value(value: repository),
    ChangeNotifierProvider<ProductListProvider>(
      create: (_) => ProductListProvider(
        getProducts: getProducts,
        searchProducts: searchProducts,
        createProduct: createProduct,
        updateProduct: updateProduct,
        deleteProduct: deleteProduct,
      ),
    ),
  ];
}
