import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../closet/closet_module.dart';
import '../closet/domain/outfit.dart';
import '../closet/presentation/closet_widgets.dart';
import '../shared/widgets/mirage_components.dart';
import '../shared/widgets/mirage_feature_components.dart';
import 'post_card.dart';
import 'social_repository.dart';

/// Share a saved AI look, a saved outfit or a photo. Pops true once published.
class PublishScreen extends StatefulWidget {
  const PublishScreen({super.key, required this.social, required this.closet});
  final SocialRepository social;
  final ClosetModule closet;
  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  static const _kinds = {'LOOK': 'Look', 'OUTFIT': 'Outfit', 'PHOTO': 'Photo'};
  final _caption = TextEditingController();
  String _kind = 'LOOK';
  PickedPhoto? _photo;
  String? _outfitId, _error;
  Future<String?>? _lookUrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Loading notifies listeners, so it starts after this first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.closet.outfits.load();
      // The pieces of the chosen outfit are previewed from the closet.
      if (!widget.closet.closet.loaded) widget.closet.closet.load();
    });
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final photo = await pickPhoto(source);
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (error) {
      if (mounted) setState(() => _error = photoProblem(error));
    }
  }

  void _choose(SavedOutfit? outfit) => setState(() {
    _outfitId = outfit?.id;
    _lookUrl = outfit != null && outfit.hasImage
        ? widget.closet.outfits.imageUrl(outfit.id)
        : null;
    _error = null;
  });

  Future<void> _publish() async {
    final missing = switch (_kind) {
      'PHOTO' when _photo == null => 'Add a photo.',
      'LOOK' when _outfitId == null => 'Choose a look.',
      'OUTFIT' when _outfitId == null => 'Choose an outfit.',
      _ => null,
    };
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.social.publish(
        kind: _kind,
        caption: _caption.text.trim(),
        photo: _kind == 'PHOTO' ? _photo?.bytes : null,
        outfitId: _outfitId,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = socialError(error);
        });
      }
    }
  }

  Widget _outfitPicker() => ListenableBuilder(
    listenable: Listenable.merge([widget.closet.outfits, widget.closet.closet]),
    builder: (context, _) {
      final outfits = widget.closet.outfits;
      if (outfits.loading && !outfits.loaded) {
        return const LinearProgressIndicator();
      }
      final options = _kind == 'LOOK'
          ? outfits.outfits.where((o) => o.hasImage).toList()
          : outfits.outfits;
      if (options.isEmpty) {
        return MirageNotice(
          outfits.error ??
              (_kind == 'LOOK'
                  ? 'No saved looks yet. Try on an outfit and tap Save Look to Outfit.'
                  : 'You have no saved outfits yet.'),
        );
      }
      final chosen = options.where((o) => o.id == _outfitId).firstOrNull;
      final pieces = [
        for (final id in chosen?.garmentIds ?? const <String>[])
          ...widget.closet.closet.garments.where((g) => g.id == id),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final outfit in options)
                ChoiceChip(
                  label: Text(outfit.name ?? 'Outfit'),
                  selected: _outfitId == outfit.id,
                  onSelected: (on) => _choose(on ? outfit : null),
                ),
            ],
          ),
          if (_kind == 'LOOK' && chosen != null) ...[
            const SizedBox(height: 8),
            FutureBuilder<String?>(
              future: _lookUrl,
              builder: (context, snapshot) =>
                  SocialPhoto(snapshot.data, height: 260),
            ),
          ],
          if (pieces.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Pieces that will be shared'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              children: [
                for (final garment in pieces)
                  SizedBox(
                    width: 90,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 90,
                          width: 90,
                          child: GarmentImage(
                            garment: garment,
                            closet: widget.closet.closet,
                          ),
                        ),
                        Text(
                          garment.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) => MirageFeaturePage(
    title: 'Share a look',
    subtitle: 'Everyone on Mirage can see what you publish.',
    onBack: () => Navigator.of(context).pop(),
    children: [
      MirageChoices(
        options: _kinds.keys,
        selected: _kind,
        label: (kind) => _kinds[kind]!,
        onSelected: (kind) {
          _kind = kind;
          _choose(null);
        },
      ),
      const SizedBox(height: 12),
      if (_kind == 'PHOTO') ...[
        if (_photo != null)
          SizedBox(height: 220, child: MiragePhoto(_photo!.bytes)),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                child: const Text('Gallery'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _pick(ImageSource.camera),
                child: const Text('Camera'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Tag an outfit (optional)'),
      ],
      _outfitPicker(),
      const SizedBox(height: 12),
      TextField(
        controller: _caption,
        maxLength: 500,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Write a caption'),
      ),
      if (_error != null) ...[
        MirageNotice(_error!, error: true),
        const SizedBox(height: 10),
      ],
      MirageButton(
        label: 'Publish',
        busy: _busy,
        arrow: false,
        onPressed: _publish,
      ),
    ],
  );
}
