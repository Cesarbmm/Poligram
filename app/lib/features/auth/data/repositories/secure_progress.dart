import 'dart:convert';

import '../../../../core/config/backend.dart';
import '../../domain/repositories/account_repository.dart';
import '../../domain/repositories/progress_repository.dart';

class SecureProgress implements ProgressRepository {
  const SecureProgress();
  static const _recovery = 'poligram.recovery-in-progress';
  static const _challenge = 'poligram.challenge';
  String _key(String id) => 'poligram.draft.$id';

  @override
  Future<Journey> restore({required bool hasSession}) async {
    final recovery = await secureStorage.read(key: _recovery) == 'true';
    if (hasSession) {
      await challenge(null);
      return Journey(recovery: recovery);
    }
    if (recovery) await recovering(false);
    final raw = await secureStorage.read(key: _challenge);
    if (raw == null) return const Journey();
    final data = jsonDecode(raw);
    if (data case {
      'email': String email,
      'purpose': String purpose,
      'sent': int sent,
    }) {
      final time = DateTime.fromMillisecondsSinceEpoch(sent, isUtc: true);
      final type = CodePurpose.values
          .where((p) => p.name == purpose)
          .firstOrNull;
      if (type != null &&
          isInstitutionalEmail(email) &&
          DateTime.now().difference(time).inHours < 24) {
        return Journey(email: email, purpose: type, sentAt: time);
      }
    }
    await challenge(null);
    return const Journey();
  }

  @override
  Future<void> challenge(Journey? journey) => secureStorage.write(
    key: _challenge,
    value: journey == null
        ? null
        : jsonEncode({
            'email': journey.email,
            'purpose': journey.purpose?.name,
            'sent': journey.sentAt?.millisecondsSinceEpoch,
          }),
  );

  @override
  Future<void> recovering(bool active) =>
      secureStorage.write(key: _recovery, value: active ? 'true' : null);

  @override
  Future<ProfileDraft> readDraft(String id) async {
    final raw = await secureStorage.read(key: _key(id));
    if (raw == null) return const ProfileDraft();
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return ProfileDraft(
      name: map['name'],
      nickname: map['nickname'],
      unit: map['unit'],
      career: map['career'],
      semester: map['semester'],
      topics: (map['topics'] as List?)?.cast<String>().toSet(),
    );
  }

  @override
  Future<void> writeDraft(String id, ProfileDraft? draft) =>
      secureStorage.write(
        key: _key(id),
        value: draft == null
            ? null
            : jsonEncode({
                'name': draft.name,
                'nickname': draft.nickname,
                'unit': draft.unit,
                'career': draft.career,
                'semester': draft.semester,
                'topics': draft.topics?.toList(),
              }),
      );
}
