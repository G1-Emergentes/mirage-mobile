import 'package:flutter/material.dart';

import '../closet/closet_module.dart';
import '../shared/theme/mirage_theme.dart';
import '../shared/widgets/mirage_feature_components.dart';
import 'comments_screen.dart';
import 'copy_look.dart';
import 'social_repository.dart';

void showSocialMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String socialError(Object error) =>
    error is SocialFailure ? error.message : 'Something went wrong. Try again.';

String timeAgo(DateTime date, [DateTime? now]) {
  final age = (now ?? DateTime.now()).difference(date);
  if (age.inMinutes < 1) return 'now';
  if (age.inHours < 1) return '${age.inMinutes} min ago';
  if (age.inDays < 1) return '${age.inHours} h ago';
  return '${age.inDays} d ago';
}

class SocialPhoto extends StatelessWidget {
  const SocialPhoto(this.url, {super.key, this.height});
  final String? url;
  final double? height;
  @override
  Widget build(BuildContext context) {
    const missing = Center(
      child: Icon(Icons.image_outlined, color: MirageColors.muted),
    );
    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: mirageNeutral,
        borderRadius: BorderRadius.circular(18),
      ),
      child: url == null
          ? missing
          : Image.network(
              url!,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => missing,
            ),
    );
  }
}

class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.social,
    required this.closet,
    required this.onRemoved,
    this.onAuthor,
  });
  final SocialPost post;
  final SocialRepository social;
  final ClosetModule closet;
  final VoidCallback onRemoved;
  final VoidCallback? onAuthor;
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showSocialMessage(context, socialError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _like() => _run(() async {
    final post = widget.post;
    await widget.social.like(post.id, !post.liked);
    post.liked = !post.liked;
    post.likes += post.liked ? 1 : -1;
  });

  void _save() => _run(() async {
    final post = widget.post;
    await widget.social.save(post.id, !post.saved);
    post.saved = !post.saved;
  });

  Future<bool> _confirm(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  /// The whole outfit, or just one of its pieces.
  Future<void> _copy([SocialPiece? only]) async {
    if (_busy ||
        !await _confirm(
          only == null ? 'Copy this outfit?' : 'Copy "${only.name}"?',
          only == null
              ? 'Its pieces are added to your closet as references and saved as an outfit.'
              : 'It is added to your closet as a reference.',
          'Copy',
        )) {
      return;
    }
    await _run(() async {
      final count = await copyLook(
        widget.closet,
        widget.social,
        widget.post,
        only: only,
      );
      if (mounted) {
        showSocialMessage(context, 'Copied $count piece(s) to your closet.');
      }
    });
  }

  Widget _piece(SocialPiece piece, double size) => SizedBox(
    width: size,
    child: InkWell(
      key: ValueKey('piece-${widget.post.id}-${piece.name}'),
      borderRadius: BorderRadius.circular(18),
      onTap: widget.post.mine || piece.imageUrl == null
          ? null
          : () => _copy(piece),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SocialPhoto(piece.imageUrl, height: size),
          Text(
            piece.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    ),
  );

  Future<void> _remove() async {
    if (!await _confirm('Delete this post?', 'It cannot be undone.', 'Delete')) {
      return;
    }
    await _run(() async {
      await widget.social.removePost(widget.post.id);
      widget.onRemoved();
    });
  }

  Future<void> _comments() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CommentsScreen(post: widget.post, social: widget.social),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) =>
      TextButton.icon(
        onPressed: _busy ? null : onTap,
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        style: TextButton.styleFrom(
          foregroundColor: MirageColors.ink,
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return Container(
      key: ValueKey('post-${post.id}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onAuthor,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.authorName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '@${post.username} · ${timeAgo(post.createdAt)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: MirageColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (post.mine)
                IconButton(
                  tooltip: 'Delete post',
                  onPressed: _busy ? null : _remove,
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
            ],
          ),
          if (post.kind != 'PHOTO') ...[
            const SizedBox(height: 6),
            MirageBadge(
              post.kind == 'LOOK' ? 'AI LOOK' : 'OUTFIT',
              color: MirageColors.lime,
            ),
          ],
          // An outfit has no picture of its own: its pieces are the content.
          if (post.kind != 'OUTFIT') ...[
            const SizedBox(height: 8),
            SocialPhoto(post.imageUrl, height: 260),
          ],
          if (post.caption.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(post.caption),
          ],
          if (post.pieces.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              post.mine ? 'Pieces used' : 'Pieces used · tap one to copy it',
              style: const TextStyle(fontSize: 11, color: MirageColors.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final piece in post.pieces)
                  _piece(piece, post.kind == 'OUTFIT' ? 130 : 80),
              ],
            ),
          ],
          Wrap(
            children: [
              _action(
                post.liked ? Icons.favorite : Icons.favorite_border,
                post.likes == 0 ? 'Like' : '${post.likes}',
                _like,
              ),
              _action(
                Icons.chat_bubble_outline,
                post.comments == 0 ? 'Comment' : '${post.comments}',
                _comments,
              ),
              _action(
                post.saved ? Icons.bookmark : Icons.bookmark_border,
                post.saved ? 'Saved' : 'Save',
                _save,
              ),
              if (!post.mine && post.pieces.isNotEmpty)
                _action(Icons.copy_outlined, 'Copy outfit', _copy),
            ],
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
        ],
      ),
    );
  }
}
