import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final backend = Provider<SupabaseClient>((ref) => Supabase.instance.client);
const secureStorage = FlutterSecureStorage();

Uri validateBackend(String value, String key, {required bool debug}) {
  final url = Uri.tryParse(value);
  if (url == null ||
      url.host.isEmpty ||
      url.userInfo.isNotEmpty ||
      key.isEmpty ||
      key.startsWith('sb_secret_')) {
    throw const FormatException(
      'Configura SUPABASE_URL y la clave publicable.',
    );
  }
  if (!key.startsWith('sb_publishable_')) {
    try {
      final payload = key.split('.')[1];
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload))),
      );
      if (claims is! Map || claims['role'] != 'anon') {
        throw const FormatException();
      }
    } on Object {
      throw const FormatException(
        'La aplicación requiere una clave publicable o anon.',
      );
    }
  }
  const debugHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
  if (url.scheme != 'https' &&
      !(debug && url.scheme == 'http' && debugHosts.contains(url.host))) {
    throw const FormatException(
      'Utiliza HTTPS o un host local permitido en depuración.',
    );
  }
  return url;
}

Future<SupabaseClient> initializeBackend() async {
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final uri = validateBackend(
    const String.fromEnvironment('SUPABASE_URL'),
    key,
    debug: kDebugMode,
  );
  final instance = await Supabase.initialize(
    url: uri.toString(),
    publishableKey: key,
    debug: false,
    authOptions: FlutterAuthClientOptions(
      detectSessionInUri: false,
      localStorage: _SessionStorage('poligram.session.${uri.host}.${uri.port}'),
    ),
  );
  return instance.client;
}

class _SessionStorage extends LocalStorage {
  const _SessionStorage(this.key);
  final String key;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async =>
      await secureStorage.containsKey(key: key);

  @override
  Future<String?> accessToken() => secureStorage.read(key: key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      secureStorage.write(key: key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => secureStorage.delete(key: key);
}
