enum CodePurpose { registration, recovery }

enum AccountStage {
  signedOut,
  unavailable,
  identity,
  academics,
  interests,
  ready,
}

class AccountProfile {
  const AccountProfile(
    this.id,
    this.displayName,
    this.nickname,
    this.careerId,
    this.semester,
    this.completed,
  );

  final String id;
  final String? displayName;
  final String? nickname;
  final String? careerId;
  final int? semester;
  final bool completed;

  AccountStage get stage {
    if (completed) return AccountStage.ready;
    if (nickname == null || displayName == null) return AccountStage.identity;
    if (careerId == null || semester == null) return AccountStage.academics;
    return AccountStage.interests;
  }
}

class AccountSnapshot {
  const AccountSnapshot(this.stage, [this.profile]);
  final AccountStage stage;
  final AccountProfile? profile;
}

class Career {
  const Career(this.id, this.unitId, this.unit, this.name, this.dual);
  final String id;
  final String unitId;
  final String unit;
  final String name;
  final bool dual;
}

class Interest {
  const Interest(this.id, this.name, this.category);
  final String id;
  final String name;
  final String category;
}

abstract interface class AccountRepository {
  Stream<void> get authChanges;
  Future<AccountSnapshot> loadAccount();
  Future<void> signIn(String email, String password);
  Future<void> register(String email, String password);
  Future<void> sendCode(String email, CodePurpose purpose);
  Future<void> verifyCode(String email, String code, CodePurpose purpose);
  Future<void> updatePassword(String password);
  Future<void> signOut();
  Future<void> saveIdentity(String displayName, String nickname);
  Future<void> saveAcademics(String careerId, int semester);
  Future<void> saveInterests(Set<String> ids, {required bool complete});
  Future<List<Career>> loadCareers();
  Future<List<Interest>> loadInterests();
  Future<Set<String>> loadSelectedInterests(String profileId);
}

String normalizedEmail(String value) => value.trim().toLowerCase();
bool isInstitutionalEmail(String value) =>
    RegExp(r'^[^@\s]+@epn\.edu\.ec$').hasMatch(normalizedEmail(value));
bool isNickname(String value) =>
    RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(value.trim().toLowerCase());
