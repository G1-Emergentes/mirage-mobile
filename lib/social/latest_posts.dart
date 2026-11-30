import 'dart:async';

import 'package:flutter/material.dart';

import '../shared/widgets/mirage_feature_components.dart';
import 'post_card.dart';
import 'social_repository.dart';

/// "Discover for You" on Home: the three newest Community posts.
class LatestPosts extends StatefulWidget {
  const LatestPosts({super.key, required this.social, required this.onOpen});
  final SocialRepository social;
  final VoidCallback onOpen;
  @override
  State<LatestPosts> createState() => _LatestPostsState();
}

class _LatestPostsState extends State<LatestPosts> {
  late final Future<List<SocialPost>> _posts = _load();
  Timer? _retry;

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }

  // A sleeping server can fail the first request, so it retries. Home must not break
  // when the social service is off: after that it shows the plain notice.
  Future<List<SocialPost>> _load() async {
    for (var attempt = 1; ; attempt++) {
      try {
        return (await widget.social.posts()).items.take(3).toList();
      } catch (_) {
        if (attempt == 3 || !mounted) return const [];
        final wait = Completer<void>();
        _retry = Timer(const Duration(seconds: 5), wait.complete);
        await wait.future;
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SocialPost>>(
    future: _posts,
    builder: (context, snapshot) {
      final posts = snapshot.data ?? const <SocialPost>[];
      if (posts.isEmpty) {
        return const MirageNotice('Explore new finds and more ways to wear.');
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: i >= posts.length
                  ? const SizedBox.shrink()
                  : InkWell(
                      key: ValueKey('latest-${posts[i].id}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: widget.onOpen,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SocialPhoto(posts[i].imageUrl, height: 120),
                          const SizedBox(height: 4),
                          Text(
                            posts[i].authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ],
      );
    },
  );
}
