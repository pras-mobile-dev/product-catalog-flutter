import 'package:flutter/foundation.dart';

import '../../core/error/app_exception.dart';
import '../../domain/entities/product.dart';
import '../../domain/usecases/create_product.dart';
import '../../domain/usecases/delete_product.dart';
import '../../domain/usecases/get_products.dart';
import '../../domain/usecases/search_products.dart';
import '../../domain/usecases/update_product.dart';

enum ListStatus { initial, loading, loadingMore, loaded, empty, error }

/// State holder for the product list screen.
///
/// Search is delegated to the API, which matches literally against the whole
/// product record (including description). That is why a query like "red" can
/// return "Beef Steak" (via "preferred"). Rather than hiding those results, the
/// UI surfaces the field that matched, so the result set is explainable.
class ProductListProvider extends ChangeNotifier {
  ProductListProvider({
    required this._getProducts,
    required this._searchProducts,
    required this._createProduct,
    required this._updateProduct,
    required this._deleteProduct,
  });

  final GetProducts _getProducts;
  final SearchProducts _searchProducts;
  final CreateProduct _createProduct;
  final UpdateProduct _updateProduct;
  final DeleteProduct _deleteProduct;

  static const int _pageSize = 20;

  List<Product> _products = [];
  List<Product> get products => List.unmodifiable(_products);

  ListStatus _status = ListStatus.initial;
  ListStatus get status => _status;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String _query = '';
  String get query => _query;

  bool _hasMore = false;
  bool get hasMore => _hasMore;

  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  /// Total matches reported by the API for the active query.
  int _total = 0;
  int get total => _total;

  /// Last request wins. Without this, a slow response for an earlier query can
  /// overwrite the result of a newer one while the user is typing.
  int _requestId = 0;

  bool get isSearching => _query.isNotEmpty;

  Future<void> loadInitial() async {
    _status = ListStatus.loading;
    _errorMessage = null;
    notifyListeners();
    await _fetchFirstPage();
  }

  /// Safe to call repeatedly. Does nothing once data has loaded or a load is
  /// already in flight.
  Future<void> ensureLoaded() async {
    if (_status != ListStatus.initial) return;
    await loadInitial();
  }

  /// Pull to refresh. The old list stays visible; RefreshIndicator draws its
  /// own spinner.
  Future<void> refresh() async {
    _isRefreshing = true;
    notifyListeners();
    await _fetchFirstPage();
    _isRefreshing = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_status != ListStatus.loaded || !_hasMore || _isRefreshing) return;

    _status = ListStatus.loadingMore;
    notifyListeners();

    final requestId = ++_requestId;
    try {
      final page = await _fetchPage(skip: _products.length);
      if (requestId != _requestId) return;

      _products = [..._products, ...page.items];
      _hasMore = page.hasMore;
      _total = page.total;
      _status = _products.isEmpty ? ListStatus.empty : ListStatus.loaded;
    } on AppException catch (e) {
      if (requestId != _requestId) return;
      // A failed page load must not wipe what is already on screen.
      _status = ListStatus.loaded;
      _errorMessage = e.message;
    }
    notifyListeners();
  }

  /// Runs a search against the API. Called with debounce from the UI.
  Future<void> search(String query) async {
    final normalized = query.trim();
    if (normalized == _query) return;

    _query = normalized;
    _status = ListStatus.loading;
    _errorMessage = null;
    notifyListeners();
    await _fetchFirstPage();
  }

  Future<void> clearSearch() => search('');

  Future<bool> addProduct(Product product) async {
    try {
      final created = await _createProduct(product);
      _products = [created, ..._products];
      _total += 1;
      _status = ListStatus.loaded;
      notifyListeners();
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> editProduct(Product product) async {
    try {
      final updated = await _updateProduct(product);
      _products = [
        for (final p in _products)
          if (p.id == updated.id) updated else p,
      ];
      notifyListeners();
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeProduct(int id) async {
    final previous = _products;
    // Remove from the UI first so the action feels immediate.
    _products = _products.where((p) => p.id != id).toList();
    _total = _total > 0 ? _total - 1 : 0;
    if (_products.isEmpty) _status = ListStatus.empty;
    notifyListeners();

    try {
      await _deleteProduct(id);
      return true;
    } on AppException catch (e) {
      _products = previous;
      _total += 1;
      _status = ListStatus.loaded;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Explains why [product] appears in the current result set.
  ///
  /// The API matches literally against the whole record, so a result can look
  /// unrelated to the query. Naming the field that matched removes the
  /// ambiguity instead of leaving the user to guess. Returns null when no
  /// explanation is needed (no active query, or the title already contains it).
  String? matchReason(Product product) {
    if (_query.isEmpty) return null;

    final needle = _query.toLowerCase();
    if (product.title.toLowerCase().contains(needle)) return null;

    if (product.brand?.toLowerCase().contains(needle) ?? false) {
      return 'Matches brand "${product.brand}"';
    }
    if (product.category.toLowerCase().contains(needle)) {
      return 'Matches category "${product.category}"';
    }
    // The remaining case is a description match, which is what produces the
    // surprising results. Say so plainly.
    return 'Matches product description';
  }

  Future<void> _fetchFirstPage() async {
    final requestId = ++_requestId;

    // Shortcut for manual UI testing without --dart-define: typing the exact
    // keyword 'loading', 'empty', or 'error' in the search field forces that
    // state.
    if (_query == 'loading') {
      _status = ListStatus.loading;
      _errorMessage = null;
      notifyListeners();
      return;
    }
    if (_query == 'empty') {
      _products = [];
      _hasMore = false;
      _total = 0;
      _status = ListStatus.empty;
      _errorMessage = null;
      notifyListeners();
      return;
    }
    if (_query == 'error') {
      _products = [];
      _hasMore = false;
      _status = ListStatus.error;
      _errorMessage =
          'Cannot reach the server. Check your internet connection.';
      notifyListeners();
      return;
    }

    try {
      final page = await _fetchPage(skip: 0);
      if (requestId != _requestId) return;

      _products = page.items;
      _hasMore = page.hasMore;
      _total = page.total;
      _status = _products.isEmpty ? ListStatus.empty : ListStatus.loaded;
      _errorMessage = null;
    } on AppException catch (e) {
      if (requestId != _requestId) return;

      if (_isRefreshing && _products.isNotEmpty) {
        // A failed refresh must not discard data the user is already reading.
        // Keep the list and surface the problem non-destructively instead.
        _errorMessage = e.message;
        _status = ListStatus.loaded;
      } else {
        // Nothing on screen to preserve, so a full error view is the honest
        // thing to show.
        _products = [];
        _hasMore = false;
        _status = ListStatus.error;
        _errorMessage = e.message;
      }
    }
    notifyListeners();
  }

  Future<dynamic> _fetchPage({required int skip}) {
    if (isSearching) {
      return _searchProducts(query: _query, limit: _pageSize, skip: skip);
    }
    return _getProducts(limit: _pageSize, skip: skip);
  }
}
