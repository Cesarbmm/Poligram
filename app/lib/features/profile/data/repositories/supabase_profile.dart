import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/media/gallery_image.dart';
import '../../domain/repositories/profile_repository.dart';

class SupabaseProfile implements ProfileRepository {
  SupabaseProfile(this._client);
  final SupabaseClient _client;

  @override
  Future<ProfileDetails?> findProfile(String id) async {
    final own = id == _client.auth.currentUser?.id;
    final row = await _client.rpc<Map<String, dynamic>?>(
      'profile_by_id',
      params: {'target_id': id},
    );
    if (row == null || row['nickname'] == null || row['career_id'] == null) {
      return null;
    }
    final settings = own
        ? await _client
              .from('profile_settings')
              .select('discoverable')
              .eq('user_id', id)
              .single()
        : null;
    return (
      id: id,
      nickname: row['nickname'] as String,
      displayName: row['display_name'] as String,
      bio: row['bio'] as String,
      avatarPath: row['avatar_path'] as String?,
      coverPath: row['cover_path'] as String?,
      careerId: row['career_id'] as String,
      careerName: row['career_name'] as String,
      semester: row['semester'] as int?,
      discoverable: settings?['discoverable'] as bool?,
    );
  }

  @override
  Future<GalleryImage?> chooseImage() => pickGalleryImage();

  @override
  Future<void> updateProfile(
    ProfileDetails original,
    ProfileDraft draft,
  ) async {
    final id = original.id;
    final params = <String, dynamic>{
      if (draft.displayName != original.displayName)
        'display_name': draft.displayName,
      if (draft.nickname != original.nickname) 'nickname': draft.nickname,
      if (draft.bio != original.bio) 'bio': draft.bio,
      if (draft.discoverable != original.discoverable)
        'discoverable': draft.discoverable,
    };
    final uploads = <ProfileImage, String>{};
    var submitted = false;

    void checkSession() {
      if (_client.auth.currentUser?.id != id) {
        throw StateError('La sesión cambió.');
      }
    }

    try {
      for (final (kind, edit) in [
        (ProfileImage.avatar, draft.avatar),
        (ProfileImage.cover, draft.cover),
      ]) {
        if (edit == null) continue;
        checkSession();
        final photo = edit.image;
        if (photo == null) {
          params[kind.field] = null;
          continue;
        }
        final path = '$id/${newMediaId()}.${photo.extension}';
        uploads[kind] = path;
        await _client.storage
            .from(kind.bucket)
            .uploadBinary(
              path,
              photo.bytes,
              fileOptions: FileOptions(contentType: photo.mime),
            );
        params[kind.field] = path;
      }
      if (params.isEmpty) return;
      checkSession();
      submitted = true;
      final previous = await _client.rpc<Map<String, dynamic>>(
        'update_my_profile',
        params: {'draft': params},
      );
      await Future.wait([
        _remove(ProfileImage.avatar, previous['old_avatar'] as String?),
        _remove(ProfileImage.cover, previous['old_cover'] as String?),
      ]);
    } catch (error) {
      // A transport failure can arrive while PostgreSQL is still linking the images.
      // Clean up only when the upload was never submitted or the database rejected it.
      final rejected =
          error is PostgrestException &&
          const {'42501', '23505', '23514'}.contains(error.code);
      if (!submitted || rejected) {
        await Future.wait(
          uploads.entries.map((entry) => _remove(entry.key, entry.value)),
        );
      }
      rethrow;
    }
  }

  Future<void> _remove(ProfileImage kind, String? path) async {
    if (path == null) return;
    try {
      await _client.storage.from(kind.bucket).remove([path]);
    } on Exception {
      // A failed cleanup must not undo a saved profile.
    }
  }

  @override
  Future<Uri> privateImage(ProfileImage image, String path) async => Uri.parse(
    await _client.storage.from(image.bucket).createSignedUrl(path, 60),
  );

  @override
  Future<List<ProfileEntry>> content(
    String id,
    ProfileSection section, {
    required int offset,
    required int limit,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      'profile_content',
      params: {
        'target_id': id,
        'section': section.name,
        'page_offset': offset,
        'page_size': limit,
      },
    );
    DateTime? date(Object? value) =>
        value == null ? null : DateTime.parse(value as String);
    return List.unmodifiable([
      for (final row in rows)
        (
          id: row['id'] as String,
          body: row['body'] as String,
          publishedAt: DateTime.parse(row['published_at'] as String),
          photoPath: row['photo_path'] as String?,
          eventId: row['event_id'] as String?,
          eventTitle: row['event_title'] as String?,
          eventStart: date(row['event_start']),
          eventEnd: date(row['event_end']),
        ),
    ]);
  }
}
