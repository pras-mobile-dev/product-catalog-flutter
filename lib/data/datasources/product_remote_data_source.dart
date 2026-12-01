import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/error/app_exception.dart';
import '../../domain/entities/paginated_products.dart';
import '../../domain/entities/product.dart';
import '../models/product_model.dart';

/// The only place that knows about HTTP. Every technical failure is mapped
/// to an AppException here.
class ProductRemoteDataSource {
  ProductRemoteDataSource({http.Client? client, this.baseUrl = _defaultBaseUrl})
      : _client = client ?? http.Client();

  static const String _defaultBaseUrl = 'https://dummyjson.com';
  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _client;
  final String baseUrl;

  Future<PaginatedProducts> fetchProducts({
    required int limit,
    required int skip,
  }) async {
    final uri = Uri.parse('$baseUrl/products?limit=$limit&skip=$skip');
    final json = await _getJson(uri);
    return _parsePaginated(json);
  }

  Future<PaginatedProducts> searchProducts({
    required String query,
    required int limit,
    required int skip,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/products/search?q=${Uri.encodeQueryComponent(query)}'
      '&limit=$limit&skip=$skip',
    );
    final json = await _getJson(uri);
    return _parsePaginated(json);
  }

  Future<Product> fetchProductById(int id) async {
    final uri = Uri.parse('$baseUrl/products/$id');
    final json = await _getJson(uri);
    return ProductModel.fromJson(json).toEntity();
  }

  Future<Product> addProduct(Product product) async {
    final uri = Uri.parse('$baseUrl/products/add');
    final json =
        await _sendJson(uri, 'POST', ProductModel.fromEntity(product).toJson());
    return ProductModel.fromJson(json).toEntity();
  }

  Future<Product> updateProduct(Product product) async {
    final uri = Uri.parse('$baseUrl/products/${product.id}');
    final json =
        await _sendJson(uri, 'PUT', ProductModel.fromEntity(product).toJson());
    return ProductModel.fromJson(json).toEntity();
  }

  Future<void> deleteProduct(int id) async {
    final uri = Uri.parse('$baseUrl/products/$id');
    await _sendJson(uri, 'DELETE', null);
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    try {
      final response = await _client.get(uri).timeout(_timeout);
      return _decode(response);
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const NetworkException('Connection timed out. Please try again.');
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    } on FormatException {
      throw const ParsingException();
    }
  }

  Future<Map<String, dynamic>> _sendJson(
    Uri uri,
    String method,
    Map<String, dynamic>? body,
  ) async {
    try {
      final request = http.Request(method, uri)
        ..headers['Content-Type'] = 'application/json';
      if (body != null) {
        request.body = jsonEncode(body);
      }

      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed);
      return _decode(response);
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const NetworkException('Connection timed out. Please try again.');
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    } on FormatException {
      throw const ParsingException();
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ServerException(response.statusCode);
    }

    // DELETE may return an empty body.
    if (response.body.trim().isEmpty) return const {};

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const ParsingException();
    }
    return decoded;
  }

  PaginatedProducts _parsePaginated(Map<String, dynamic> json) {
    final rawItems = json['products'];
    if (rawItems is! List) {
      throw const ParsingException();
    }

    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .map((model) => model.toEntity())
        .toList();

    final total = json['total'] is int ? json['total'] as int : items.length;
    final skip = json['skip'] is int ? json['skip'] as int : 0;
    final limit = json['limit'] is int ? json['limit'] as int : items.length;

    return PaginatedProducts(
      items: items,
      total: total,
      skip: skip,
      limit: limit,
    );
  }

  void dispose() => _client.close();
}
