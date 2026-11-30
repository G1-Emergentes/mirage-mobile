import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../shared/config/app_environment.dart';

class BodyPhotoFailure implements Exception {
  const BodyPhotoFailure(this.message);
  final String message;
}

/// The body photo kept privately in the user's account (IAM), used for outfit previews.
abstract class BodyPhotoRepository {
  /// Null when no photo was saved.
  Future<Uint8List?> load();
  Future<void> save(Uint8List jpeg);
  Future<void> remove();
}

class DioBodyPhotoRepository implements BodyPhotoRepository {
  DioBodyPhotoRepository({required this.accessToken, Dio? dio})
    : _dio = dio ?? Dio() {
    // The gateway does not route /body-photo, so IAM can be addressed directly.
    const iam = String.fromEnvironment(
      'BODY_PHOTO_BASE_URL',
      defaultValue: AppEnvironment.bodyPhotoUrl,
    );
    _dio.options = BaseOptions(
      baseUrl: iam.isEmpty ? '${AppEnvironment.local().apiBaseUrl}/api/v1' : iam,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 60),
    );
  }
  final Dio _dio;
  final Future<String> Function() accessToken;

  Future<Options> _auth() async =>
      Options(headers: {'Authorization': 'Bearer ${await accessToken()}'});

  @override
  Future<Uint8List?> load() async {
    try {
      final link = (await _dio.get<Map<String, dynamic>>(
        '/body-photo',
        options: await _auth(),
      )).data!['url'] as String;
      // A signed link: it carries its own permission, no bearer token.
      final image = await Dio().get<List<int>>(
        link,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(image.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw const BodyPhotoFailure('Could not load your saved photo.');
    }
  }

  @override
  Future<void> save(Uint8List jpeg) async {
    // The private bucket only takes JPEG.
    if (jpeg.length < 3 || jpeg[0] != 0xFF || jpeg[1] != 0xD8) {
      throw const BodyPhotoFailure('Only JPG photos can be saved.');
    }
    try {
      final link = (await _dio.post<Map<String, dynamic>>(
        '/body-photo/upload',
        options: await _auth(),
      )).data!['url'] as String;
      await Dio().put<void>(
        link,
        data: Stream.value(jpeg),
        options: Options(
          headers: {
            Headers.contentTypeHeader: 'image/jpeg',
            Headers.contentLengthHeader: jpeg.length,
          },
        ),
      );
    } on DioException {
      throw const BodyPhotoFailure('Could not save your photo.');
    }
  }

  @override
  Future<void> remove() async {
    try {
      await _dio.delete<void>('/body-photo', options: await _auth());
    } on DioException {
      throw const BodyPhotoFailure('Could not remove your photo.');
    }
  }
}
