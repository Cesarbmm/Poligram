import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/social_repository.dart';

class SupabaseSocial implements SocialRepository {
  SupabaseSocial(this._client);
  final SupabaseClient _client;

  @override
  Future<List<DiscoveryPerson>> recommendPeople({int limit = 20}) =>
      _people('recommend_people', {'item_limit': limit});

  @override
  Future<DiscoveryPerson?> findPerson(String id) async {
    final row = await _client.rpc<Map<String, dynamic>?>(
      'profile_by_id',
      params: {'target_id': id},
    );
    return row == null || row['nickname'] == null ? null : _person(row);
  }

  @override
  Future<List<DiscoveryPerson>> explore(
    ExploreFilter filter, {
    required int limit,
  }) => _people('explore_people', {
    'query_text': filter.query,
    'unit_filter': filter.unitId,
    'career_filter': filter.careerId,
    'page_offset': filter.offset,
    'page_size': limit,
  });

  @override
  Future<FriendshipState> connection(String id) async =>
      FriendshipState.values.byName(
        await _client.rpc<String>(
          'connection_state',
          params: {'target_id': id},
        ),
      );

  @override
  Future<List<DiscoveryPerson>> connections(
    ConnectionList section, {
    required int offset,
    required int limit,
  }) => _people('my_connections', {
    'section': section.name,
    'page_offset': offset,
    'page_size': limit,
  });

  @override
  Future<void> changeConnection(String id, ConnectionAction action) async {
    await _client.rpc<void>(
      'change_connection',
      params: {'target_id': id, 'action': action.name},
    );
  }

  Future<List<DiscoveryPerson>> _people(
    String rpc,
    Map<String, Object?> params,
  ) async {
    final rows = await _client.rpc<List<dynamic>>(rpc, params: params);
    return List.unmodifiable(
      rows.map((row) => _person(row as Map<String, dynamic>)),
    );
  }

  DiscoveryPerson _person(Map<String, dynamic> row) => DiscoveryPerson(
    row['id'] as String,
    row['display_name'] as String,
    row['nickname'] as String,
    List<String>.unmodifiable((row['reasons'] as List?) ?? const []),
    careerName: row['career_name'] as String?,
  );
}
