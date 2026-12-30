import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../../core/media/gallery_image.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../../feed/presentation/providers/feed.dart';
import '../../data/repositories/supabase_profile.dart';
import '../../domain/repositories/profile_repository.dart';

final profileRepository = Provider<ProfileRepository>(
  (ref) => SupabaseProfile(ref.watch(backend)),
);

final profileDetails = FutureProvider.autoDispose
    .family<ProfileDetails?, String>((ref, id) {
      ref.watch(account.select((value) => value.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref.watch(profileRepository).findProfile(id);
    });

typedef PrivateImageKey = ({ProfileImage image, String path});

final profileImage = FutureProvider.autoDispose.family<Uri, PrivateImageKey>((
  ref,
  key,
) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(profileRepository).privateImage(key.image, key.path);
});

const profilePageSize = 15;

typedef ProfileContentPage = ({String id, ProfileSection section, int offset});

final profileContent = FutureProvider.autoDispose
    .family<List<ProfileEntry>, ProfileContentPage>((ref, page) async {
      ref.watch(account.select((value) => value.value?.profile?.id));
      ref.watch(recommendationRevision);
      ref.watch(publicationsRevision);
      Timer? expiration;
      ref.onDispose(() => expiration?.cancel());
      final rows = await ref
          .watch(profileRepository)
          .content(
            page.id,
            page.section,
            offset: page.offset,
            limit: profilePageSize + 1,
          );
      if (ref.mounted && page.section == ProfileSection.activity) {
        final now = DateTime.now();
        final endTimes =
            rows
                .map((entry) => entry.eventEnd)
                .whereType<DateTime>()
                .where((date) => date.isAfter(now))
                .toList()
              ..sort();
        if (endTimes.isNotEmpty) {
          expiration = Timer(
            endTimes.first.difference(now),
            ref.invalidateSelf,
          );
        }
      }
      return rows;
    });

final profileEditor = NotifierProvider.autoDispose<ProfileEditor, bool>(
  ProfileEditor.new,
);

class ProfileEditor extends Notifier<bool> {
  @override
  bool build() => false;

  Future<GalleryImage?> chooseImage() async {
    if (state) return null;
    state = true;
    try {
      return await ref.read(profileRepository).chooseImage();
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> save(ProfileDetails original, ProfileDraft draft) async {
    if (state) return;
    state = true;
    try {
      await ref.read(profileRepository).updateProfile(original, draft);
      if (ref.mounted && ref.read(account).value?.profile?.id == original.id) {
        ref
            .read(account.notifier)
            .profileUpdated(
              original.id,
              displayName: draft.displayName,
              nickname: draft.nickname,
            );
        ref.invalidate(recommendationRevision);
      }
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
