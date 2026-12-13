import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../data/repositories/supabase_social.dart';
import '../../domain/repositories/social_repository.dart';

final socialRepository = Provider<SocialRepository>(
  (ref) => SupabaseSocial(ref.watch(backend)),
);

final people = FutureProvider.autoDispose((ref) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(socialRepository).recommendPeople();
});

final person = FutureProvider.autoDispose.family<DiscoveryPerson?, String>((
  ref,
  id,
) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  return ref.watch(socialRepository).findPerson(id);
});
