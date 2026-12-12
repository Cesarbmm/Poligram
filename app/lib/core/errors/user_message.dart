import 'package:supabase_flutter/supabase_flutter.dart';

String userMessage(Object error) => switch (error) {
  AuthException(code: 'email_not_confirmed') =>
    'Verifica tu correo para continuar.',
  AuthException(code: 'invalid_credentials') =>
    'Revisa el correo y la contraseña.',
  AuthException(code: 'otp_expired') =>
    'El código es inválido o caducó. Solicita uno nuevo.',
  AuthException(code: 'over_email_send_rate_limit') =>
    'Espera un momento antes de pedir otro código.',
  AuthException(code: 'same_password') =>
    'Elige una contraseña distinta a la anterior.',
  PostgrestException(code: '23505') => 'Ese nickname ya está en uso.',
  PostgrestException(code: '23514' || '23503') =>
    'Revisa los datos ingresados.',
  _ => 'No pudimos completar la operación. Revisa tu conexión e inténtalo de nuevo.',
};
