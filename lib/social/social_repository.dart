import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../closet/infrastructure/dio_closet_repository.dart';
import '../shared/config/app_environment.dart';

class SocialFailure implements Exception {
  const SocialFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class SocialPiece {
  SocialPiece.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      category = json['category'] as String,
      subcategory = json['subcategory'] as String?,
      colors = List<String>.from(json['colors'] as List? ?? const []),
      styles = List<String>.from(json['styles'] as List? ?? const []),
      imageUrl = json['image_url'] as String?;
  final String name, category;
  final String? subcategory, imageUrl;
  final List<String> colors, styles;
}

class SocialPost {
  SocialPost.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      kind = json['kind'] as String? ?? 'PHOTO',
      caption = json['caption'] as String,
      imageUrl = json['image_url'] as String?,
      authorId = json['author']['user_id'] as String,
      authorName = json['author']['display_name'] as String,
      username = json['author']['username'] as String,
      createdAt = DateTime.parse(json['created_at'] as String),
      pieces = [
        for (final p in json['pieces'] as List)
          SocialPiece.fromJson(p as Map<String, dynamic>),
      ],
      likes = json['likes'] as int,
      comments = json['comments'] as int,
      liked = json['liked'] as bool,
      saved = json['saved'] as bool,
      mine = json['mine'] as bool;
  /// PHOTO, OUTFIT or LOOK.
  final String id, kind, caption, authorId, authorName, username;
  final String? imageUrl;
  final DateTime createdAt;
  final List<SocialPiece> pieces;
  final bool mine;
  // Changed in place by the card so a like does not reload the feed.
  int likes, comments;
  bool liked, saved;
}

class SocialPage {
  const SocialPage(this.items, [this.nextBefore]);
  final List<SocialPost> items;
  final String? nextBefore;
}

class SocialProfile {
  SocialProfile.fromJson(Map<String, dynamic> json)
    : id = json['user_id'] as String,
      username = json['username'] as String,
      displayName = json['display_name'] as String,
      bio = json['bio'] as String,
      followers = json['followers'] as int,
      following = json['following'] as int,
      looks = json['looks'] as int,
      followed = json['followed'] as bool,
      me = json['me'] as bool;
  final String id, username, displayName, bio;
  final int followers, following, looks;
  final bool followed, me;
}

class SocialComment {
  SocialComment.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      body = json['body'] as String,
      authorName =
          (json['author'] as Map?)?['display_name'] as String? ?? 'Mirage user',
      mine = json['mine'] as bool;
  final String id, body, authorName;
  final bool mine;
}

abstract class SocialRepository {
  /// mode: all, following or saved.
  Future<SocialPage> posts({
    String mode = 'all',
    String? author,
    String? query,
    String? before,
  });
  Future<void> publish({
    required String kind,
    required String caption,
    Uint8List? photo,
    String? outfitId,
  });
  Future<void> removePost(String id);
  Future<void> like(String postId, bool on);
  Future<void> save(String postId, bool on);
  Future<List<SocialComment>> comments(String postId);
  Future<SocialComment> addComment(String postId, String body);
  Future<void> removeComment(String id);
  Future<List<SocialProfile>> people(String query);

  /// Null id: the signed-in user's own profile.
  Future<SocialProfile> profile([String? id]);
  Future<SocialProfile> updateProfile({
    required String username,
    required String displayName,
    required String bio,
  });
  Future<void> follow(String userId, bool on);

  /// Bytes of a signed photo link, to copy a shared piece into the closet.
  Future<Uint8List> download(String url);
  void close();
}

class DioSocialRepository implements SocialRepository {
  DioSocialRepository({Dio? dio, String? baseUrl, required this.accessToken})
    : _dio = dio ?? Dio() {
    _dio.options = BaseOptions(
      baseUrl:
          baseUrl ??
          '${serviceUrl(const String.fromEnvironment('SOCIAL_BASE_URL', defaultValue: AppEnvironment.socialUrl), 8083)}/social',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
    );
  }
  final Dio _dio;
  final Future<String> Function() accessToken;

  Future<T> _guard<T>(Future<T> Function(Options auth) action) async {
    try {
      return await action(
        Options(headers: {'Authorization': 'Bearer ${await accessToken()}'}),
      );
    } on DioException catch (e) {
      final data = e.response?.data;
      final error = data is Map ? data['error'] : null;
      final code = error is Map ? error['code'] : null;
      throw SocialFailure(
        e.response == null
            ? 'Could not reach the community server.'
            : switch (code) {
                'UNAUTHENTICATED' => 'Your session ended. Sign in again.',
                'CONFLICT' => 'That username is already taken.',
                'INVALID_ARGUMENT' => 'Some of the details are not valid.',
                'NOT_FOUND' => 'This is no longer available.',
                _ => 'The community is temporarily unavailable.',
              },
      );
    }
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) => _guard(
    (auth) async => (await _dio.get<Map<String, dynamic>>(
      path,
      queryParameters: query,
      options: auth,
    )).data!,
  );

  Future<void> _toggle(String path, bool on) => _guard((auth) async {
    await _dio.request<void>(
      path,
      options: auth.copyWith(method: on ? 'PUT' : 'DELETE'),
    );
  });

  @override
  Future<SocialPage> posts({
    String mode = 'all',
    String? author,
    String? query,
    String? before,
  }) async {
    final page = await _get('/posts', {
      'mode': mode,
      'author': ?author,
      'q': ?query,
      'before': ?before,
    });
    return SocialPage([
      for (final p in page['items'] as List)
        SocialPost.fromJson(p as Map<String, dynamic>),
    ], page['next_before'] as String?);
  }

  @override
  Future<void> publish({
    required String kind,
    required String caption,
    Uint8List? photo,
    String? outfitId,
  }) => _guard((auth) async {
    await _dio.post<void>(
      '/posts',
      data: {
        'kind': kind,
        'caption': caption,
        if (photo != null) 'photo': base64Encode(photo),
        'outfit_id': ?outfitId,
      },
      options: auth,
    );
  });

  @override
  Future<void> removePost(String id) => _toggle('/posts/$id', false);
  @override
  Future<void> like(String postId, bool on) =>
      _toggle('/posts/$postId/like', on);
  @override
  Future<void> save(String postId, bool on) =>
      _toggle('/posts/$postId/save', on);

  @override
  Future<List<SocialComment>> comments(String postId) async => [
    for (final c in (await _get('/posts/$postId/comments'))['items'] as List)
      SocialComment.fromJson(c as Map<String, dynamic>),
  ];

  @override
  Future<SocialComment> addComment(String postId, String body) => _guard(
    (auth) async => SocialComment.fromJson(
      (await _dio.post<Map<String, dynamic>>(
        '/posts/$postId/comments',
        data: {'body': body},
        options: auth,
      )).data!,
    ),
  );

  @override
  Future<void> removeComment(String id) => _toggle('/comments/$id', false);

  @override
  Future<List<SocialProfile>> people(String query) async => [
    for (final p in (await _get('/people', {'q': query}))['items'] as List)
      SocialProfile.fromJson(p as Map<String, dynamic>),
  ];

  @override
  Future<SocialProfile> profile([String? id]) async => SocialProfile.fromJson(
    await _get(id == null ? '/me' : '/people/$id'),
  );

  @override
  Future<SocialProfile> updateProfile({
    required String username,
    required String displayName,
    required String bio,
  }) => _guard(
    (auth) async => SocialProfile.fromJson(
      (await _dio.put<Map<String, dynamic>>(
        '/me',
        data: {
          'username': username,
          'display_name': displayName,
          'bio': bio,
        },
        options: auth,
      )).data!,
    ),
  );

  @override
  Future<void> follow(String userId, bool on) =>
      _toggle('/people/$userId/follow', on);

  @override
  Future<Uint8List> download(String url) async {
    try {
      // A signed link: it carries its own permission, no bearer token.
      final response = await Dio().get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data!);
    } on DioException {
      throw const SocialFailure('Could not download a photo.');
    }
  }

  @override
  void close() => _dio.close();
}
