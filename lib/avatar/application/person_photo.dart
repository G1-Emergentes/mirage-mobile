import 'dart:typed_data';

/// Full-body photo used for outfit previews.
///
/// Previews send it with the request (`person_photo`) instead of the saved avatar photo.
/// This is the in-memory copy; the saved one lives in the account (BodyPhotoRepository).
/// Cleared on sign-out.
class PersonPhoto {
  PersonPhoto._();
  static Uint8List? bytes;
}
