import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/social_repository.dart';

class SupabaseSocial implements SocialRepository {
  SupabaseSocial(this._client);
  final SupabaseClient _client;

  @override
  Future<List<DiscoveryPerson>> recommendPeople({int limit = 20}) async {
    final rows = await _client.rpc<List<dynamic>>(
      'recommend_people',
      params: {'item_limit': limit},
    );
    return rows.map((row) => _person(row as Map<String, dynamic>)).toList();
  }

  @override
  Future<DiscoveryPerson?> findPerson(String id) async {
    final row = await _client
        .from('profiles')
        .select('id, display_name, nickname')
        .eq('id', id)
        .maybeSingle();
    return row == null || row['nickname'] == null ? null : _person(row);
  }

  DiscoveryPerson _person(Map<String, dynamic> row) => DiscoveryPerson(
    row['id'] as String,
    row['display_name'] as String,
    row['nickname'] as String,
    (row['reasons'] as List?)?.cast<String>() ?? const [],
  );
}
