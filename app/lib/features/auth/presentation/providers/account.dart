import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../data/repositories/secure_progress.dart';
import '../../data/repositories/supabase_accounts.dart';
import '../../domain/repositories/account_repository.dart';
import '../../domain/repositories/progress_repository.dart';

final currentTime = Provider<DateTime Function()>((ref) => DateTime.now);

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

  Future<void> signIn(String email, String password) async {
    await _repo.signIn(email, password);
    await ref.read(authJourney.notifier).clear();
  }

  Future<void> signOut() async {
    await _repo.signOut();
    ref.read(finishing.notifier).dismiss();
    await ref.read(authJourney.notifier).clear();
  }

  Future<void> saveIdentity(String name, String nickname) async {
    await _repo.saveIdentity(name, nickname);
    await _refreshProfile();
  }

  // Reflect a confirmed edit without restarting the session or onboarding.
  void profileUpdated(
    String id, {
    required String displayName,
    required String nickname,
  }) {
    final current = state.value?.profile;
    if (current == null || current.id != id || !current.completed) return;
    state = AsyncData(
      AccountSnapshot(
        AccountStage.ready,
        AccountProfile(
          id,
          displayName,
          nickname,
          current.careerId,
          current.semester,
          true,
        ),
      ),
    );
  }

  Future<void> saveAcademics(String careerId, int? semester) async {
    await _repo.saveAcademics(careerId, semester);
    await _refreshProfile();
  }

  Future<void> _refreshProfile() async {
    final id = state.value?.profile?.id;
    final next = await _repo.loadAccount();
    if (ref.mounted && state.value?.profile?.id == id) state = AsyncData(next);
  }

  Future<void> saveInterests(Set<String> ids, {required bool complete}) async {
    final id = state.requireValue.profile!.id;
    await _repo.saveInterests(ids, complete: complete);
    ref.invalidate(selectedInterests(id));
    ref.invalidate(recommendationRevision);
    if (complete) {
      ref.read(finishing.notifier).show(id);
      await _refreshProfile();
      unawaited(ref.read(draftWriter).save(id, null));
    }
  }
}

final progressRepository = Provider<ProgressRepository>(
  (ref) => const SecureProgress(),
);
final initialJourney = Provider<Journey>((ref) => const Journey());
final authJourney = NotifierProvider<AuthJourney, Journey>(AuthJourney.new);

class AuthJourney extends Notifier<Journey> {
  ProgressRepository get _store => ref.read(progressRepository);
  AccountRepository get _repo => ref.read(accountRepository);
  @override
  Journey build() => ref.watch(initialJourney);

  Future<void> register(String email, String password) async {
    await _repo.register(email, password);
    await _remember(email, CodePurpose.registration);
  }

  Future<void> send(String email, CodePurpose purpose) async {
    if (state.email == normalizedEmail(email) &&
        state.purpose == purpose &&
        state.remaining(ref.read(currentTime)()) > 0) {
      return;
    }
    await _repo.sendCode(email, purpose);
    await _remember(email, purpose);
  }

  Future<void> _remember(String email, CodePurpose purpose) async {
    final next = Journey(
      email: normalizedEmail(email),
      purpose: purpose,
      sentAt: ref.read(currentTime)().toUtc(),
    );
    await _store.challenge(next);
    state = next;
  }

  Future<void> verify(String email, String code, CodePurpose purpose) async {
    // Auth may emit a signed-in session before verifyCode returns.
    if (purpose == CodePurpose.recovery) {
      await _store.recovering(true);
      state = Journey(
        email: email,
        purpose: purpose,
        recovery: true,
        sentAt: state.sentAt,
      );
    }
    try {
      await _repo.verifyCode(email, code, purpose);
    } catch (_) {
      if (purpose == CodePurpose.recovery) {
        await _store.recovering(false);
        state = Journey(email: email, purpose: purpose, sentAt: state.sentAt);
      }
      rethrow;
    }
    await _store.challenge(null);
    if (purpose == CodePurpose.registration) state = const Journey();
  }

  Future<void> updatePassword(String password) async {
    await _repo.updatePassword(password);
    await clear();
  }

  Future<void> clear() async {
    if (state.recovery) await _store.recovering(false);
    if (state.pending) await _store.challenge(null);
    state = const Journey();
  }
}

final nicknameCheck = FutureProvider.autoDispose.family<bool, String>((
  ref,
  value,
) async {
  final repo = ref.watch(accountRepository);
  await Future<void>.delayed(const Duration(milliseconds: 380));
  if (!ref.mounted) return false;
  return repo.nicknameAvailable(value);
});

final finishing = NotifierProvider<Completion, String?>(Completion.new);

class Completion extends Notifier<String?> {
  @override
  String? build() => null;
  void show(String id) => state = id;
  void dismiss() => state = null;
}

final draftWriter = Provider(
  (ref) => DraftWriter(ref.watch(progressRepository)),
);
final recommendationRevision = Provider((ref) => Object());
final profileDraft = FutureProvider.autoDispose
    .family<ProfileDraft, (String, int)>(
      (ref, key) => ref.watch(draftWriter).load(key.$1),
    );

// Preserve write order across fast edits, route changes and completion.
class DraftWriter {
  DraftWriter(this.repo);
  final ProgressRepository repo;
  Future<void> _pending = Future.value();

  Future<ProfileDraft> load(String id) async {
    await _pending;
    return repo.readDraft(id);
  }

  Future<void> save(String id, ProfileDraft? draft) {
    final write = _pending.then((_) => repo.writeDraft(id, draft));
    _pending = write.catchError((Object _) {});
    return _pending;
  }
}
