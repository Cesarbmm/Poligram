typedef ProfileDetails = ({
  String id,
  String nickname,
  String displayName,
  String? avatarPath,
  String? coverPath,
  String careerId,
  int? semester,
});

abstract interface class ProfileRepository {
  Future<ProfileDetails?> findProfile(String id);
  Future<void> updateOwnIdentity({
    required String displayName,
    required String nickname,
  });
  Future<void> linkOwnAvatar(String privatePath);
}
