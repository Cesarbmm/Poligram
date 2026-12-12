import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poligram/app/router/router.dart';
import 'package:poligram/app/theme/poligram_theme.dart';
import 'package:poligram/core/config/backend.dart';
import 'package:poligram/features/auth/domain/repositories/account_repository.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('valida el dominio exacto y normaliza nombre de usuario', () {
    expect(isInstitutionalEmail(' Persona@EPN.EDU.EC '), isTrue);
    expect(isInstitutionalEmail('alguien@epn.edu.ec.invalid'), isFalse);
    expect(isInstitutionalEmail('alguien@sub.epn.edu.ec'), isFalse);
    expect(isInstitutionalEmail('al guien@epn.edu.ec'), isFalse);
    expect(isNickname(' Poli_08 '), isTrue);
    expect(isNickname('poli.08'), isFalse);
  });

  test('solo permite HTTP en desarrollo y hosts previstos', () {
    const key = 'sb_publishable_test';
    expect(
      validateBackend('http://10.0.2.2:54321', key, debug: true).host,
      '10.0.2.2',
    );
    expect(
      () => validateBackend('http://10.0.2.2:54321', key, debug: false),
      throwsFormatException,
    );
    expect(
      () => validateBackend('http://example.com', key, debug: true),
      throwsFormatException,
    );
    expect(
      () =>
          validateBackend('https://example.com', 'sb_secret_test', debug: true),
      throwsFormatException,
    );
  });

  test('enruta según verificación, onboarding y recuperación', () {
    expect(accountRedirect('/mensajes', null, recovery: false), '/cargando');
    expect(
      accountRedirect('/mensajes', AccountStage.signedOut, recovery: false),
      '/bienvenida',
    );
    expect(
      accountRedirect('/mensajes', AccountStage.academics, recovery: false),
      '/onboarding/estudios',
    );
    expect(
      accountRedirect('/mensajes', AccountStage.ready, recovery: true),
      '/recuperar/clave',
    );
    expect(
      accountRedirect('/mensajes', AccountStage.ready, recovery: false),
      isNull,
    );
  });

  test('usa los tokens aprobados y la zona de Ecuador continental', () {
    tz.initializeTimeZones();
    final ecuador = tz.TZDateTime.from(
      DateTime.utc(2026, 12, 10, 3),
      tz.getLocation('America/Guayaquil'),
    );
    expect((ecuador.day, ecuador.hour), (9, 22));
    final light = poligramTheme(Brightness.light);
    final dark = poligramTheme(Brightness.dark);
    expect(light.colorScheme.primary, const Color(0xff193c8c));
    expect(dark.colorScheme.primary, const Color(0xff91aeff));
    expect(light.scaffoldBackgroundColor, const Color(0xfffaf9f6));
    expect(dark.scaffoldBackgroundColor, const Color(0xff121316));
  });
}
