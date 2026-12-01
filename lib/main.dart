import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/di/dependency_injection.dart';
import 'core/theme/app_theme.dart';
import 'presentation/screens/product_list_screen.dart';

void main() {
  runApp(const ProductCatalogApp());
}

/// Technical test Flutter Developer - PropNex.
/// Clean Architecture, Provider, paket http.
class ProductCatalogApp extends StatelessWidget {
  const ProductCatalogApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Dependencies are assembled in one place.
    return MultiProvider(
      providers: buildAppDependencies(),
      child: MaterialApp(
        title: 'Product Catalog',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const ProductListScreen(),
      ),
    );
  }
}
