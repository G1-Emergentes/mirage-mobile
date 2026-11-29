import 'dart:typed_data';

import 'package:miragemobile/social/social_repository.dart';

SocialPost fakePost() => SocialPost.fromJson({
  'id': 'p1',
  'caption': 'Lavender days',
  'image_url': null,
  'author': {'user_id': 'u2', 'display_name': 'Mia Chen', 'username': 'mia'},
  'created_at': '2026-11-29T10:00:00Z',
  'pieces': [
    {
      'name': 'Cardigan',
      'category': 'TOP',
      'colors': ['PURPLE'],
      'styles': <String>[],
      'image_url': 'https://example.test/piece',
    },
  ],
  'likes': 0,
  'comments': 0,
  'liked': false,
  'saved': false,
  'mine': false,
});

class FakeSocialRepository implements SocialRepository {
  List<SocialPost> items = [];
  Uint8List bytes = Uint8List(0);
  final log = <String>[];

  @override
  Future<SocialPage> posts({
    String mode = 'all',
    String? author,
    String? query,
    String? before,
  }) async => SocialPage(items);

  @override
  Future<void> like(String postId, bool on) async =>
      log.add('like $postId $on');

  @override
  Future<List<SocialComment>> comments(String postId) async => [];

  @override
  Future<SocialComment> addComment(String postId, String body) async {
    log.add('comment $postId $body');
    return SocialComment.fromJson({
      'id': 'c1',
      'body': body,
      'author': {'display_name': 'Me'},
      'mine': true,
    });
  }

  @override
  Future<Uint8List> download(String url) async => bytes;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
