import 'package:flutter/material.dart';

import '../closet/closet_module.dart';
import '../shared/theme/mirage_theme.dart';
import '../shared/widgets/mirage_feature_components.dart';
import 'post_card.dart';
import 'post_feed.dart';
import 'social_repository.dart';

/// Public profile with its looks and shared wardrobe. A null userId is my own profile.
class SocialProfileScreen extends StatefulWidget {
  const SocialProfileScreen({
    super.key,
    required this.social,
    required this.closet,
    this.userId,
  });
  final SocialRepository social;
  final ClosetModule closet;
  final String? userId;
  @override
  State<SocialProfileScreen> createState() => _SocialProfileScreenState();
}

class _SocialProfileScreenState extends State<SocialProfileScreen> {
  SocialProfile? _profile;
  String? _error;
  String _tab = 'Looks';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.social.profile(
        _profile?.id ?? widget.userId,
      );
      if (mounted) {
        setState(() {
          _profile = profile;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = socialError(error));
    }
  }

  Future<void> _follow() async {
    final profile = _profile!;
    setState(() => _busy = true);
    try {
      await widget.social.follow(profile.id, !profile.followed);
      await _load();
    } catch (error) {
      if (mounted) showSocialMessage(context, socialError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final saved = await showDialog<SocialProfile>(
      context: context,
      builder: (_) =>
          _EditProfileDialog(social: widget.social, profile: _profile!),
    );
    if (saved != null && mounted) setState(() => _profile = saved);
  }

  Widget _stat(int value, String label) => Expanded(
    child: Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: MirageColors.muted),
        ),
      ],
    ),
  );

  Widget _wardrobe(List<SocialPost> posts) {
    // The closet stays private: only pieces the person published are listed.
    final pieces = {
      for (final post in posts)
        for (final piece in post.pieces) '${piece.category}/${piece.name}': piece,
    }.values.toList();
    if (pieces.isEmpty) {
      return const MirageNotice('No shared pieces yet.');
    }
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final piece in pieces)
            SizedBox(
              width: (constraints.maxWidth - 12) / 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SocialPhoto(piece.imageUrl, height: 140),
                  const SizedBox(height: 4),
                  Text(piece.name, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return MirageFeaturePage(
      title: 'Profile',
      onBack: () => Navigator.of(context).pop(),
      children: [
        if (profile == null && _error != null) ...[
          MirageNotice(_error!, error: true),
          TextButton(onPressed: _load, child: const Text('Try again')),
        ] else if (profile == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: MirageColors.lavender,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MirageFeatureTitle(profile.displayName, size: 26),
                Text(
                  '@${profile.username}',
                  style: const TextStyle(color: MirageColors.muted),
                ),
                if (profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(profile.bio),
                ],
                const SizedBox(height: 12),
                if (profile.me)
                  OutlinedButton(
                    onPressed: _edit,
                    child: const Text('Edit profile'),
                  )
                else
                  FilledButton(
                    onPressed: _busy ? null : _follow,
                    child: Text(profile.followed ? 'Following' : 'Follow'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _stat(profile.looks, 'Public looks'),
              _stat(profile.followers, 'Followers'),
              _stat(profile.following, 'Following'),
            ],
          ),
          const SizedBox(height: 14),
          MirageChoices(
            options: const ['Looks', 'Wardrobe'],
            selected: _tab,
            label: (tab) => tab,
            onSelected: (tab) => setState(() => _tab = tab),
          ),
          const SizedBox(height: 12),
          PostFeed(
            key: ValueKey('profile-$_tab'),
            social: widget.social,
            closet: widget.closet,
            author: profile.id,
            builder: _tab == 'Wardrobe' ? _wardrobe : null,
          ),
        ],
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.social, required this.profile});
  final SocialRepository social;
  final SocialProfile profile;
  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final _name = TextEditingController(text: widget.profile.displayName);
  late final _username = TextEditingController(text: widget.profile.username);
  late final _bio = TextEditingController(text: widget.profile.bio);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final saved = await widget.social.updateProfile(
        username: _username.text.trim().toLowerCase(),
        displayName: _name.text.trim(),
        bio: _bio.text.trim(),
      );
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = socialError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit profile'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          TextField(
            controller: _username,
            maxLength: 30,
            decoration: const InputDecoration(
              labelText: 'Username',
              helperText: 'Letters, numbers, dot or underscore',
            ),
          ),
          TextField(
            controller: _bio,
            maxLength: 200,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Bio'),
          ),
          if (_error != null) MirageNotice(_error!, error: true),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}
