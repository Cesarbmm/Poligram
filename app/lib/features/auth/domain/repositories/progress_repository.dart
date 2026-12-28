import 'account_repository.dart';

class Journey {
  const Journey({this.email, this.purpose, this.sentAt, this.recovery = false});
  final String? email;
  final CodePurpose? purpose;
  final DateTime? sentAt;
  final bool recovery;
  bool get pending => email != null && purpose != null;

  int remaining(DateTime now, {int seconds = 15}) => sentAt == null
      ? 0
      : (seconds - now.difference(sentAt!).inSeconds).clamp(0, seconds);
}

class ProfileDraft {
  const ProfileDraft({
    this.name,
    this.nickname,
    this.unit,
    this.career,
    this.semester,
    this.topics,
  });
  final String? name;
  final String? nickname;
  final String? unit;
  final String? career;
  final int? semester;
  final Set<String>? topics;

  ProfileDraft identity(String name, String nickname) => ProfileDraft(
    name: name,
    nickname: nickname,
    unit: unit,
    career: career,
    semester: semester,
    topics: topics,
  );
  ProfileDraft academics(String? unit, String? career, int? semester) =>
      ProfileDraft(
        name: name,
        nickname: nickname,
        unit: unit,
        career: career,
        semester: semester,
        topics: topics,
      );
  ProfileDraft interests(Set<String> ids) => ProfileDraft(
    name: name,
    nickname: nickname,
    unit: unit,
    career: career,
    semester: semester,
    topics: Set.unmodifiable(ids),
  );
}

abstract interface class ProgressRepository {
  Future<Journey> restore({required bool hasSession});
  Future<void> challenge(Journey? journey);
  Future<void> recovering(bool active);
  Future<ProfileDraft> readDraft(String id);
  Future<void> writeDraft(String id, ProfileDraft? draft);
}
