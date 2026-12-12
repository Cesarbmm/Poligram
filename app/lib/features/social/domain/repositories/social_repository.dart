class DiscoveryPerson {
  const DiscoveryPerson(this.id, this.displayName, this.nickname, this.reasons);
  final String id;
  final String displayName;
  final String nickname;
  final List<String> reasons;
}

abstract interface class SocialRepository {
  Future<List<DiscoveryPerson>> recommendPeople({int limit = 20});
  Future<DiscoveryPerson?> findPerson(String id);
}
