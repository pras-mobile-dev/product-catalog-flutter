import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:product_catalog/core/error/app_exception.dart';
import 'package:product_catalog/data/datasources/product_remote_data_source.dart';
import 'package:product_catalog/data/models/product_model.dart';

/// Pengujian layer data. Memastikan pemetaan JSON dan penanganan error
/// berjalan sesuai kontrak, tanpa memanggil jaringan sungguhan.
void main() {
  group('ProductModel.fromJson', () {
    test('memetakan JSON lengkap dengan benar', () {
      final model = ProductModel.fromJson({
        'id': 1,
        'title': 'Sepatu',
        'description': 'Sepatu lari',
        'category': 'footwear',
        'price': 99.5,
        'stock': 12,
        'rating': 4.5,
        'thumbnail': 'https://example.com/a.webp',
        'brand': 'Nike',
      });

      expect(model.id, 1);
      expect(model.title, 'Sepatu');
      expect(model.price, 99.5);
      expect(model.stock, 12);
      expect(model.brand, 'Nike');
    });

    test('toleran terhadap tipe yang berbeda dari dokumentasi', () {
      // API publik kadang mengirim angka sebagai string.
      final model = ProductModel.fromJson({
        'id': '7',
        'title': 'Tas',
        'price': '25.75',
        'stock': '3',
        'rating': '4',
      });

      expect(model.id, 7);
      expect(model.price, 25.75);
      expect(model.stock, 3);
      expect(model.rating, 4.0);
    });

    test('memakai nilai default saat field hilang', () {
      final model = ProductModel.fromJson({'id': 1});

      expect(model.title, '');
      expect(model.price, 0);
      expect(model.stock, 0);
      expect(model.brand, isNull);
    });
  });

  group('ProductRemoteDataSource', () {
    test('mengurai daftar produk dan metadata paginasi', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/products');
        expect(request.url.queryParameters['limit'], '20');
        expect(request.url.queryParameters['skip'], '0');

        return http.Response(
          jsonEncode({
            'products': [
              {
                'id': 1,
                'title': 'A',
                'description': 'd',
                'category': 'c',
                'price': 10,
                'stock': 5,
                'rating': 4.0,
                'thumbnail': 't',
              },
            ],
            'total': 100,
            'skip': 0,
            'limit': 20,
          }),
          200,
        );
      });

      final dataSource = ProductRemoteDataSource(client: client);
      final page = await dataSource.fetchProducts(limit: 20, skip: 0);

      expect(page.items, hasLength(1));
      expect(page.total, 100);
      expect(page.hasMore, isTrue);
      expect(page.nextSkip, 1);
    });

    test('menandai hasMore=false saat data sudah habis', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'products': [
              {
                'id': 1,
                'title': 'A',
                'description': 'd',
                'category': 'c',
                'price': 10,
                'stock': 5,
                'rating': 4.0,
                'thumbnail': 't',
              },
            ],
            'total': 1,
            'skip': 0,
            'limit': 20,
          }),
          200,
        );
      });

      final dataSource = ProductRemoteDataSource(client: client);
      final page = await dataSource.fetchProducts(limit: 20, skip: 0);

      expect(page.hasMore, isFalse);
    });

    test('melempar ServerException saat status code bukan 2xx', () async {
      final client = MockClient((_) async => http.Response('Not found', 404));
      final dataSource = ProductRemoteDataSource(client: client);

      expect(
        () => dataSource.fetchProducts(limit: 20, skip: 0),
        throwsA(isA<ServerException>()),
      );
    });

    test('melempar NetworkException saat koneksi gagal', () async {
      final client = MockClient((_) async {
        throw http.ClientException('Connection refused');
      });
      final dataSource = ProductRemoteDataSource(client: client);

      expect(
        () => dataSource.fetchProducts(limit: 20, skip: 0),
        throwsA(isA<NetworkException>()),
      );
    });

    test('melempar ParsingException saat body bukan JSON objek', () async {
      final client = MockClient((_) async => http.Response('[1,2,3]', 200));
      final dataSource = ProductRemoteDataSource(client: client);

      expect(
        () => dataSource.fetchProducts(limit: 20, skip: 0),
        throwsA(isA<ParsingException>()),
      );
    });

    test('meng-encode query pencarian dengan benar', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/products/search');
        expect(request.url.queryParameters['q'], 'sepatu lari');
        return http.Response(
          jsonEncode({'products': [], 'total': 0, 'skip': 0, 'limit': 20}),
          200,
        );
      });

      final dataSource = ProductRemoteDataSource(client: client);
      await dataSource.searchProducts(query: 'sepatu lari', limit: 20, skip: 0);
    });
  });
}
