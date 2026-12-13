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
    if (careerId == null) return AccountStage.academics;
    return AccountStage.interests;
  }
}

class AccountSnapshot {
  const AccountSnapshot(this.stage, [this.profile]);
  final AccountStage stage;
  final AccountProfile? profile;
}

class Career {
  const Career(
    this.id,
    this.unitId,
    this.unit,
    this.name,
    this.dual, {
    required this.levelCount,
    this.previousLevelCount,
    this.weights = const {},
  });
  final String id;
  final String unitId;
  final String unit;
  final String name;
  final bool dual;
  final int levelCount;
  final int? previousLevelCount;
  final Map<String, int> weights;

  bool accepts(int? level) =>
      level == null ||
      (level >= 0 && level <= (previousLevelCount ?? levelCount));

  List<Interest> suggestions(List<Interest> catalog) {
    final candidates = catalog
        .where((i) => i.category == 'academic' && weights.containsKey(i.id))
        .toList();
    candidates.sort((a, b) {
      final byWeight = weights[b.id]!.compareTo(weights[a.id]!);
      return byWeight != 0 ? byWeight : a.name.compareTo(b.name);
    });
    return candidates.take(8).toList(growable: false);
  }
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
  Future<bool> nicknameAvailable(String nickname);
  Future<void> saveIdentity(String displayName, String nickname);
  Future<void> saveAcademics(String careerId, int? semester);
  Future<void> saveInterests(Set<String> ids, {required bool complete});
  Future<List<Career>> loadCareers();
  Future<List<Interest>> loadInterests();
  Future<Set<String>> loadSelectedInterests(String profileId);
}

String normalizedEmail(String value) => value.trim().toLowerCase();
bool isInstitutionalEmail(String value) =>
    RegExp(r'^[^@\s.]+(?:\.[^@\s.]+)*@epn\.edu\.ec$')
        .hasMatch(normalizedEmail(value));
bool isNickname(String value) =>
    RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(value.trim().toLowerCase());

class UnconfirmedEmail implements Exception {
  const UnconfirmedEmail();
}
