import 'package:flutter/material.dart';

import '../closet/closet_module.dart';
import '../shared/widgets/mirage_feature_components.dart';
import 'post_card.dart';
import 'post_feed.dart';
import 'profile_screen.dart';
import 'publish_screen.dart';
import 'social_repository.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({
    super.key,
    required this.social,
    required this.closet,
    required this.navigation,
    required this.onHome,
  });
  final SocialRepository social;
  final ClosetModule closet;
  final Widget navigation;
  final VoidCallback onHome;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const _tabs = {
    'all': 'For You',
    'following': 'Following',
    'saved': 'Saved',
  };
  String _mode = 'all';
  bool _searching = false;
  String _query = '';
  List<SocialProfile> _people = const [];
  // A new number rebuilds the feed, which loads it again.
  int _version = 0;

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) setState(() => _version++);
  }

  void _openProfile([String? userId]) => _open(
    SocialProfileScreen(
      social: widget.social,
      closet: widget.closet,
      userId: userId,
    ),
  );

  Future<void> _search(String value) async {
    final query = value.trim();
    setState(() {
      _query = query;
      _people = const [];
    });
    if (query.isEmpty) return;
    try {
      final people = await widget.social.people(query);
      // A slower answer to an older search is ignored.
      if (mounted && query == _query) setState(() => _people = people);
    } catch (error) {
      if (mounted) showSocialMessage(context, socialError(error));
    }
  }

  @override
  Widget build(BuildContext context) => MirageFeaturePage(
    title: 'Community',
    subtitle: 'Discover styles and looks from other users.',
    onBack: widget.onHome,
    action: 'search',
    actionLabel: 'Search Community',
    onAction: () => setState(() {
      _searching = !_searching;
      _query = '';
      _people = const [];
    }),
    navigation: widget.navigation,
    children: [
      if (_searching)
        TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          decoration: const InputDecoration(
            hintText: 'Search people and looks',
          ),
        ),
      Row(
        children: [
          Expanded(
            child: FilledButton(
              onPressed: () => _open(
                PublishScreen(social: widget.social, closet: widget.closet),
              ),
              child: const Text('Share a look'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: _openProfile,
              child: const Text('My profile'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (!_searching)
        MirageChoices(
          options: _tabs.keys,
          selected: _mode,
          label: (mode) => _tabs[mode]!,
          onSelected: (mode) => setState(() => _mode = mode),
        ),
      for (final person in _people)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: Text(person.displayName),
          subtitle: Text('@${person.username}'),
          onTap: () => _openProfile(person.id),
        ),
      const SizedBox(height: 10),
      PostFeed(
        key: ValueKey('feed-$_mode-$_query-$_version'),
        social: widget.social,
        closet: widget.closet,
        mode: _searching ? 'all' : _mode,
        query: _query.isEmpty ? null : _query,
        onAuthor: _openProfile,
        empty: switch (_mode) {
          'following' => 'Follow people to see their looks here.',
          'saved' => 'Looks you save appear here.',
          _ => 'No looks yet. Be the first to share one.',
        },
      ),
    ],
  );
}
