import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/product.dart';
import '../models/product_model.dart';

/// Stores CRUD changes on device.
///
/// dummyjson does not actually persist POST/PUT/DELETE results, so without this
/// a newly added product disappears as soon as the list is refreshed.
class ProductLocalDataSource {
  static const String _createdKey = 'local_created_products';
  static const String _updatedKey = 'local_updated_products';
  static const String _deletedKey = 'local_deleted_product_ids';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Product>> getCreatedProducts() async {
    final prefs = await _prefs;
    return _decodeList(prefs.getString(_createdKey));
  }

  Future<Map<int, Product>> getUpdatedProducts() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_updatedKey);
    if (raw == null || raw.isEmpty) return {};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};

      final result = <int, Product>{};
      decoded.forEach((key, value) {
        final id = int.tryParse(key);
        if (id != null && value is Map<String, dynamic>) {
          result[id] = ProductModel.fromJson(value).toEntity();
        }
      });
      return result;
    } on FormatException {
      return {};
    }
  }

  Future<Set<int>> getDeletedProductIds() async {
    final prefs = await _prefs;
    final raw = prefs.getStringList(_deletedKey) ?? const [];
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> saveCreatedProduct(Product product) async {
    final prefs = await _prefs;
    final current = await getCreatedProducts();
    final updated = [...current.where((p) => p.id != product.id), product];
    await prefs.setString(
      _createdKey,
      jsonEncode(updated
          .map(ProductModel.fromEntity)
          .map((m) => m.toJsonWithId())
          .toList()),
    );
  }

  Future<void> saveUpdatedProduct(Product product) async {
    final prefs = await _prefs;
    final current = await getUpdatedProducts();
    current[product.id] = product;
    await prefs.setString(
      _updatedKey,
      jsonEncode(
        current.map(
          (key, value) =>
              MapEntry('$key', ProductModel.fromEntity(value).toJsonWithId()),
        ),
      ),
    );
  }

  Future<void> saveDeletedProductId(int id) async {
    final prefs = await _prefs;
    final current = await getDeletedProductIds();
    current.add(id);
    await prefs.setStringList(_deletedKey, current.map((e) => '$e').toList());
  }

  /// Used when the deleted product was one the user created locally.
  Future<void> removeCreatedProduct(int id) async {
    final prefs = await _prefs;
    final current = await getCreatedProducts();
    final updated = current.where((p) => p.id != id).toList();
    await prefs.setString(
      _createdKey,
      jsonEncode(updated
          .map(ProductModel.fromEntity)
          .map((m) => m.toJsonWithId())
          .toList()),
    );
  }

  List<Product> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .map((model) => model.toEntity())
          .toList();
    } on FormatException {
      return const [];
    }
  }
}
