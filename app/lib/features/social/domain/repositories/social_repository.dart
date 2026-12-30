class DiscoveryPerson {
  const DiscoveryPerson(
    this.id,
    this.displayName,
    this.nickname,
    this.reasons, {
    this.careerName,
  });

  final String id;
  final String displayName;
  final String nickname;
  final List<String> reasons;
  final String? careerName;
}

enum FriendshipState { none, incoming, outgoing, friends, declined }

enum ConnectionAction {
  request,
  accept,
  reject,
  cancel,
  remove,
  block,
  unblock,
}

enum ConnectionList {
  incoming('Recibidas'),
  outgoing('Enviadas'),
  friends('Amistades'),
  blocked('Bloqueados');

  const ConnectionList(this.label);
  final String label;
}

typedef ExploreFilter = ({
  String query,
  String? unitId,
  String? careerId,
  int offset,
});

abstract interface class SocialRepository {
  Future<List<DiscoveryPerson>> recommendPeople({int limit = 20});
  Future<DiscoveryPerson?> findPerson(String id);
  Future<List<DiscoveryPerson>> explore(
    ExploreFilter filter, {
    required int limit,
  });
  Future<FriendshipState> connection(String id);
  Future<List<DiscoveryPerson>> connections(
    ConnectionList section, {
    required int offset,
    required int limit,
  });
  Future<void> changeConnection(String id, ConnectionAction action);
}
