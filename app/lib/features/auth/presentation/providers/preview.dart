import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/progress_repository.dart';

bool isLocalPreviewHost(String url) {
  final uri = Uri.tryParse(url);
  return kDebugMode &&
      uri != null &&
      {'http', 'https'}.contains(uri.scheme) &&
      uri.userInfo.isEmpty &&
      {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
}

final allowPreview = Provider(
  (ref) => isLocalPreviewHost(const String.fromEnvironment('SUPABASE_URL')),
);

// This provider is only overridden inside the isolated preview container.
final previewSession = Provider<PreviewSession?>((ref) => null);

class PreviewSession extends ValueNotifier<int> {
  PreviewSession() : super(1);
  ProfileDraft draft = const ProfileDraft();
  void next() => value++;
  void previous() => value--;
}
