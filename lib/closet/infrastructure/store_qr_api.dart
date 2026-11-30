import 'package:dio/dio.dart';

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
          options: Options(
            headers: {'Authorization': 'Bearer ${await accessToken()}'},
          ),
        );
      });

  void close() => _dio.close(force: true);
}
