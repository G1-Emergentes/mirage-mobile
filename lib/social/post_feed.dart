import 'package:flutter/material.dart';

import '../closet/closet_module.dart';
import '../shared/widgets/mirage_feature_components.dart';
import 'post_card.dart';
import 'social_repository.dart';

/// A paged list of posts inside a scrolling page. Give it a new key to reload it.
class PostFeed extends StatefulWidget {
  const PostFeed({
    super.key,
    required this.social,
    required this.closet,
    this.mode = 'all',
    this.author,
    this.query,
    this.empty = 'No looks here yet.',
    this.onAuthor,
    this.builder,
  });
  final SocialRepository social;
  final ClosetModule closet;
  final String mode, empty;
  final String? author, query;
  final ValueChanged<String>? onAuthor;

  /// Draws the loaded posts another way (the shared wardrobe grid).
  final Widget Function(List<SocialPost>)? builder;
  @override
  State<PostFeed> createState() => _PostFeedState();
}

class _PostFeedState extends State<PostFeed> {
  List<SocialPost> _posts = [];
  String? _next, _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.social.posts(
        mode: widget.mode,
        author: widget.author,
        query: widget.query,
        before: _next,
      );
      if (!mounted) return;
      _posts = [..._posts, ...page.items];
      _next = page.nextBefore;
    } catch (error) {
      _error = socialError(error);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.builder != null && _posts.isNotEmpty)
        widget.builder!(_posts)
      else
        for (final post in _posts)
          PostCard(
            key: ValueKey('card-${post.id}'),
            post: post,
            social: widget.social,
            closet: widget.closet,
            onAuthor: widget.onAuthor == null
                ? null
                : () => widget.onAuthor!(post.authorId),
            onRemoved: () => setState(
              () => _posts = [..._posts.where((p) => p.id != post.id)],
            ),
          ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_error != null) ...[
        MirageNotice(_error!, error: true),
        TextButton(onPressed: _load, child: const Text('Try again')),
      ] else if (_posts.isEmpty)
        MirageNotice(widget.empty)
      else if (_next != null)
        TextButton(onPressed: _load, child: const Text('Load more')),
    ],
  );
}
