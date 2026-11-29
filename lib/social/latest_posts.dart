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
  // Home must not break when the social service is off: a failure shows the plain notice.
  late final Future<List<SocialPost>> _posts = widget.social
      .posts()
      .then((page) => page.items.take(3).toList())
      .catchError((_) => <SocialPost>[]);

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
