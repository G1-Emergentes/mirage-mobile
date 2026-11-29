import 'package:flutter/material.dart';

import '../shared/widgets/mirage_feature_components.dart';
import 'post_card.dart';
import 'social_repository.dart';

class CommentsScreen extends StatefulWidget {
  const CommentsScreen({super.key, required this.post, required this.social});
  final SocialPost post;
  final SocialRepository social;
  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final _text = TextEditingController();
  List<SocialComment>? _comments;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final comments = await widget.social.comments(widget.post.id);
      if (mounted) setState(() => _comments = comments);
    } catch (error) {
      if (mounted) setState(() => _error = socialError(error));
    }
  }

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

  void _send() {
    final body = _text.text.trim();
    if (body.isEmpty || _comments == null) return;
    _run(() async {
      final saved = await widget.social.addComment(widget.post.id, body);
      _comments = [..._comments!, saved];
      widget.post.comments++;
      _text.clear();
    });
  }

  void _remove(SocialComment comment) => _run(() async {
    await widget.social.removeComment(comment.id);
    _comments = [..._comments!.where((c) => c.id != comment.id)];
    widget.post.comments--;
  });

  @override
  Widget build(BuildContext context) => MirageFeaturePage(
    title: 'Comments',
    onBack: () => Navigator.of(context).pop(),
    children: [
      // The field sits above the list so the floating stylist button never covers it.
      TextField(
        key: const ValueKey('comment-field'),
        controller: _text,
        maxLength: 300,
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => _send(),
        decoration: InputDecoration(
          hintText: 'Add a comment',
          suffixIcon: IconButton(
            tooltip: 'Send comment',
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send),
          ),
        ),
      ),
      if (_error != null) ...[
        MirageNotice(_error!, error: true),
        TextButton(onPressed: _load, child: const Text('Try again')),
      ] else if (_comments == null)
        const Center(child: CircularProgressIndicator())
      else if (_comments!.isEmpty)
        const MirageNotice('No comments yet.')
      else
        for (final comment in _comments!)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              comment.authorName,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(comment.body),
            trailing: comment.mine
                ? IconButton(
                    tooltip: 'Delete comment',
                    onPressed: _busy ? null : () => _remove(comment),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  )
                : null,
          ),
    ],
  );
}
