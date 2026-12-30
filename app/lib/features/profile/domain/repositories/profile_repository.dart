import '../../../../core/media/gallery_image.dart';

typedef ProfileDetails = ({
  String id,
  String nickname,
  String displayName,
  String bio,
  String? avatarPath,
  String? coverPath,
  String careerId,
  String careerName,
  int? semester,
  bool? discoverable,
});

enum ProfileImage {
  avatar('avatars', 'avatar_path'),
  cover('covers', 'cover_path'),
  publication('post-media', '');

  const ProfileImage(this.bucket, this.field);
  final String bucket;
  final String field;
}

class ImageEdit {
  const ImageEdit.replace(GalleryImage photo) : image = photo;
  const ImageEdit.remove() : image = null;
  final GalleryImage? image;
}

typedef ProfileDraft = ({
  String displayName,
  String nickname,
  String bio,
  bool discoverable,
  ImageEdit? avatar,
  ImageEdit? cover,
});

enum ProfileSection {
  posts('Publicaciones'),
  photos('Fotos'),
  activity('Actividad'),
  history('Historial');

  const ProfileSection(this.label);
  final String label;
}

typedef ProfileEntry = ({
  String id,
  String body,
  DateTime publishedAt,
  String? photoPath,
  String? eventId,
  String? eventTitle,
  DateTime? eventStart,
  DateTime? eventEnd,
});

abstract interface class ProfileRepository {
  Future<ProfileDetails?> findProfile(String id);
  Future<GalleryImage?> chooseImage();
  Future<void> updateProfile(ProfileDetails original, ProfileDraft draft);
  Future<Uri> privateImage(ProfileImage image, String path);
  Future<List<ProfileEntry>> content(
    String id,
    ProfileSection section, {
    required int offset,
    required int limit,
  });
}
