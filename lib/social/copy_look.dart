import '../closet/closet_module.dart';
import '../closet/domain/garment.dart';
import '../closet/domain/outfit.dart';
import '../closet/presentation/closet_widgets.dart';
import 'social_repository.dart';

/// Copies a shared look into the user's own closet: each piece becomes a garment marked as
/// a reference (it is inspiration, not something they own) and they are saved as an outfit.
/// With [only], just that piece is copied and no outfit is made.
/// Returns how many pieces were copied.
Future<int> copyLook(
  ClosetModule closet,
  SocialRepository social,
  SocialPost post, {
  SocialPiece? only,
}) async {
  final ids = <String>[];
  try {
    for (final piece in only == null ? post.pieces : [only]) {
      final url = piece.imageUrl;
      if (url == null) continue;
      final bytes = await social.download(url);
      final type = sniffContentType(bytes);
      if (type == null) continue;
      final garment = await closet.closet.add(
        GarmentDraft(
          name: piece.name,
          category: piece.category,
          subcategory: piece.subcategory,
          colors: piece.colors,
          styles: piece.styles,
          description: 'Reference from @${post.username}',
        ),
        bytes,
        type,
      );
      ids.add(garment.id);
    }
    if (ids.isEmpty) {
      throw const SocialFailure('This look has no pieces to copy.');
    }
    if (only == null) {
      await closet.outfits.create(
        OutfitDetails(name: 'From @${post.username}'),
        ids,
      );
    }
    return ids.length;
  } catch (_) {
    // All or nothing: a retry must not leave duplicated reference pieces behind.
    for (final id in ids) {
      await closet.closet.remove(id).catchError((_) {});
    }
    rethrow;
  }
}
