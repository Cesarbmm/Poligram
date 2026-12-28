import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/account_repository.dart';
import '../catalog.dart';

class SupabaseAccounts implements AccountRepository {
  SupabaseAccounts(this._client);
  final SupabaseClient _client;

  @override
  Stream<void> get authChanges => _client.auth.onAuthStateChange
      .where((data) => data.event != AuthChangeEvent.tokenRefreshed)
      .map((_) {});

  @override
  Future<AccountSnapshot> loadAccount() async {
    final user = _client.auth.currentSession?.user;
    if (user == null) return const AccountSnapshot(AccountStage.signedOut);
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) return const AccountSnapshot(AccountStage.unavailable);
    final profile = AccountProfile(
      user.id,
      row['display_name'] as String?,
      row['nickname'] as String?,
      row['career_id'] as String?,
      row['semester'] as int?,
      row['onboarding_completed_at'] != null,
    );
    return AccountSnapshot(profile.stage, profile);
  }

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(
        email: normalizedEmail(email),
        password: password,
      );
    } on AuthException catch (error) {
      if (error.code == 'email_not_confirmed') throw const UnconfirmedEmail();
      rethrow;
    }
  }

  @override
  Future<void> register(String email, String password) async {
    await _client.auth.signUp(
      email: normalizedEmail(email),
      password: password,
    );
  }

  @override
  Future<void> sendCode(String email, CodePurpose purpose) async {
    switch (purpose) {
      case CodePurpose.registration:
        await _client.auth.resend(
          type: OtpType.signup,
          email: normalizedEmail(email),
        );
      case CodePurpose.recovery:
        await _client.auth.resetPasswordForEmail(normalizedEmail(email));
    }
  }

  @override
  Future<void> verifyCode(
    String email,
    String code,
    CodePurpose purpose,
  ) async {
    await _client.auth.verifyOTP(
      email: normalizedEmail(email),
      token: code.trim(),
      type: purpose == CodePurpose.registration
          ? OtpType.email
          : OtpType.recovery,
    );
  }

  @override
  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  @override
  Future<void> signOut() => _client.auth.signOut(scope: SignOutScope.local);

  @override
  Future<bool> nicknameAvailable(String nickname) => _client.rpc<bool>(
    'nickname_available',
    params: {'nickname_value': nickname},
  );

  @override
  Future<void> saveIdentity(String displayName, String nickname) async {
    await _client.rpc(
      'save_onboarding_identity',
      params: {
        'name_value': displayName.trim(),
        'nickname_value': nickname.trim().toLowerCase(),
      },
    );
  }

  @override
  Future<void> saveAcademics(String careerId, int? semester) async {
    await _client.rpc(
      'save_onboarding_academics',
      params: {'career_value': careerId, 'semester_value': semester},
    );
  }

  @override
  Future<void> saveInterests(Set<String> ids, {required bool complete}) async {
    await _client.rpc(
      'save_interests',
      params: {'interest_ids': ids.toList(), 'complete_onboarding': complete},
    );
  }

  @override
  Future<List<Career>> loadCareers() async {
    final rows = await _client
        .from('careers')
        .select(
          'id, unit_id, name, modality, level_count, previous_level_count, '
          'academic_units(name), career_interests(interest_id, weight)',
        )
        .order('name', ascending: true);
    return rows.map(careerFromRow).toList();
  }

  @override
  Future<List<Interest>> loadInterests() async {
    final rows = await _client
        .from('interests')
        .select('id, name, category')
        .order('name', ascending: true);
    return rows.map(interestFromRow).toList();
  }

  @override
  Future<Set<String>> loadSelectedInterests(String profileId) async {
    final rows = await _client
        .from('user_interests')
        .select('interest_id')
        .eq('user_id', profileId);
    return rows.map((row) => row['interest_id'] as String).toSet();
  }
}
