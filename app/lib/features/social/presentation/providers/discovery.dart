import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../data/repositories/supabase_social.dart';
import '../../domain/repositories/social_repository.dart';

final socialRepository = Provider<SocialRepository>(
  (ref) => SupabaseSocial(ref.watch(backend)),
);

const socialPageSize = 20;

final explorePeople = FutureProvider.autoDispose
    .family<List<DiscoveryPerson>, ExploreFilter>((ref, filter) {
      ref.watch(account.select((value) => value.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref
          .watch(socialRepository)
          .explore(filter, limit: socialPageSize + 1);
    });

final connection = FutureProvider.autoDispose.family<FriendshipState, String>((
  ref,
  id,
) {
  ref.watch(account.select((value) => value.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(socialRepository).connection(id);
});

typedef ConnectionsPage = ({ConnectionList section, int offset});

final connections = FutureProvider.autoDispose
    .family<List<DiscoveryPerson>, ConnectionsPage>((ref, page) {
      ref.watch(account.select((value) => value.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref
          .watch(socialRepository)
          .connections(
            page.section,
            offset: page.offset,
            limit: socialPageSize + 1,
          );
    });

final connectionActions = NotifierProvider.autoDispose
    .family<ConnectionActions, bool, String>(ConnectionActions.new);

class ConnectionActions extends Notifier<bool> {
  ConnectionActions(this.id);
  final String id;

  @override
  bool build() => false;

  Future<void> apply(ConnectionAction action) async {
    if (state) return;
    final viewer = ref.read(account).value?.profile?.id;
    state = true;
    try {
      await ref.read(socialRepository).changeConnection(id, action);
    } finally {
      if (ref.mounted) {
        state = false;
        if (ref.read(account).value?.profile?.id == viewer) {
          ref.invalidate(recommendationRevision);
        }
      }
    }
  }
}
