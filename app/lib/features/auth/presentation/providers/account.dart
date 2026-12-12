import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../data/repositories/supabase_accounts.dart';
import '../../domain/repositories/account_repository.dart';

final accountRepository = Provider<AccountRepository>(
  (ref) => SupabaseAccounts(ref.watch(backend)),
);
final account = AsyncNotifierProvider<AccountController, AccountSnapshot>(
  AccountController.new,
);
final careers = FutureProvider.autoDispose(
  (ref) => ref.watch(accountRepository).loadCareers(),
);
final interests = FutureProvider.autoDispose(
  (ref) => ref.watch(accountRepository).loadInterests(),
);
final selectedInterests = FutureProvider.autoDispose
    .family<Set<String>, String>(
      (ref, profileId) =>
          ref.watch(accountRepository).loadSelectedInterests(profileId),
    );

// Auth replays events to new subscribers. A profile refresh must keep the
// subscription alive so it does not process those events again.
final _authRevision = StreamProvider<int>((ref) async* {
  final changes = ref.watch(accountRepository).authChanges;
  var revision = 0;
  await for (final _ in changes) {
    yield ++revision;
  }
});

class AccountController extends AsyncNotifier<AccountSnapshot> {
  AccountRepository get _repo => ref.read(accountRepository);

  @override
  Future<AccountSnapshot> build() {
    final repo = ref.watch(accountRepository);
    final authRevision = ref.watch(_authRevision);
    if (authRevision case AsyncError(:final error, :final stackTrace)) {
      return Future.error(error, stackTrace);
    }
    return repo.loadAccount();
  }

  Future<void> signIn(String email, String password) =>
      _repo.signIn(email, password);
  Future<void> register(String email, String password) =>
      _repo.register(email, password);
  Future<void> sendCode(String email, CodePurpose purpose) =>
      _repo.sendCode(email, purpose);
  Future<void> verifyCode(String email, String code, CodePurpose purpose) =>
      _repo.verifyCode(email, code, purpose);
  Future<void> updatePassword(String password) =>
      _repo.updatePassword(password);
  Future<void> signOut() => _repo.signOut();

  Future<void> saveIdentity(String name, String nickname) async {
    await _repo.saveIdentity(name, nickname);
    ref.invalidateSelf();
  }

  Future<void> saveAcademics(String careerId, int semester) async {
    await _repo.saveAcademics(careerId, semester);
    ref.invalidateSelf();
  }

  Future<void> saveInterests(Set<String> ids, {required bool complete}) async {
    await _repo.saveInterests(ids, complete: complete);
    final id = state.value?.profile?.id;
    if (id != null) ref.invalidate(selectedInterests(id));
    if (complete) ref.invalidateSelf();
  }
}

final authJourney = NotifierProvider<AuthJourney, Journey>(AuthJourney.new);
const _recoveryKey = 'poligram.recovery-in-progress';

class Journey {
  const Journey({this.email, this.purpose, this.recovery = false});
  final String? email;
  final CodePurpose? purpose;
  final bool recovery;
}

final initialRecovery = Provider<bool>((ref) => false);

class AuthJourney extends Notifier<Journey> {
  static Future<bool> restore({required bool hasSession}) async {
    final pending = await secureStorage.read(key: _recoveryKey) == 'true';
    if (pending && !hasSession) await secureStorage.delete(key: _recoveryKey);
    return pending && hasSession;
  }

  @override
  Journey build() => Journey(recovery: ref.watch(initialRecovery));

  void challenge(String email, CodePurpose purpose) {
    state = Journey(email: normalizedEmail(email), purpose: purpose);
  }

  Future<void> startRecovery() async {
    await secureStorage.write(key: _recoveryKey, value: 'true');
    state = Journey(email: state.email, purpose: state.purpose, recovery: true);
  }

  Future<void> clear() async {
    await secureStorage.delete(key: _recoveryKey);
    state = const Journey();
  }
}
