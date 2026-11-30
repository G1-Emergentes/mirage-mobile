import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../domain/closet_repository.dart';
import 'dio_closet_repository.dart';

class StoreQrApi {
  StoreQrApi({required this.accessToken})
    : _dio = Dio(
        BaseOptions(
          baseUrl: serviceUrl(
            const String.fromEnvironment('STORE_CATALOG_BASE_URL'),
            8086,
          ),
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 55),
        ),
      );

  final Future<String> Function() accessToken;
  final Dio _dio;

  Future<Options> _auth({String? contentType, int? length}) async => Options(
    contentType: contentType,
    headers: {
      'Authorization': 'Bearer ${await accessToken()}',
      Headers.contentLengthHeader: ?length,
    },
  );

  Future<List<Map<String, dynamic>>> ownedStores() => guardCalls(() async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/stores',
        options: await _auth(),
      );
      return response.data!.cast<Map<String, dynamic>>();
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 404 || status == 405) {
        throw const ClosetException('STORE_LIST_ROUTE_UNAVAILABLE');
      }
      rethrow;
    }
  });

  Future<Map<String, dynamic>> createStore(String name) => guardCalls(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/stores',
      data: {'name': name},
      options: await _auth(),
    );
    return response.data!;
  });

  Future<String> uploadCatalogPhoto(
    String storeId,
    Uint8List bytes,
    String contentType,
  ) => guardCalls(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/stores/$storeId/catalog/images',
      data: Stream<List<int>>.value(bytes),
      options: await _auth(contentType: contentType, length: bytes.length),
    );
    return response.data!['image_url'] as String;
  });

  Future<Map<String, dynamic>> publishItem(
    String storeId,
    String sku,
    Map<String, String> item,
  ) => guardCalls(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/stores/$storeId/catalog/by-sku/$sku',
      data: item,
      queryParameters: {'create_only': 'true'},
      options: await _auth(),
    );
    return response.data!;
  });

  Future<Map<String, dynamic>> issueExhibitionQr(String itemId) =>
      guardCalls(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/catalog/$itemId/qr',
          data: {'kind': 'EXHIBITION'},
          options: await _auth(),
        );
        return response.data!;
      });

  Future<Map<String, dynamic>> exhibition(String code) => guardCalls(
    () async => (await _dio.get<Map<String, dynamic>>('/qr/$code')).data!,
  );

  Future<void> redeem(String code) => _write('/qr/redeem', {'code': code});

  Future<void> saveReference(String itemId) =>
      _write('/catalog/$itemId/wardrobe', {});

  Future<void> _write(String path, Map<String, String> payload) =>
      guardCalls(() async {
        await _dio.post<Map<String, dynamic>>(
          path,
          data: payload,
          options: await _auth(),
        );
      });

  void close() => _dio.close(force: true);
}
