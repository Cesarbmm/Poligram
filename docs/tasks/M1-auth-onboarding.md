# M1 — Autenticación y onboarding

Mejorar la calidad visual y la experiencia del recorrido inicial en Android, conservando la lógica funcional y las garantías de seguridad de la Fase 0. El trabajo se hará desde `feat/auth-onboarding`, basada en `develop`.

## Alcance

- Bienvenida con la identidad visual y los recursos de marca de Poligram.
- Login y registro con correo institucional y contraseña, verificación por OTP y recuperación de contraseña.
- Nombre visible, nickname único e información académica, con selección rápida de intereses.
- Onboarding reanudable, persistencia de sesión y acceso al feed según el estado de la cuenta.
- Animaciones breves y microinteracciones que respeten la preferencia de reducir movimiento.
- Accesibilidad, adaptación al teclado y al escalado de texto, con estados de carga y error en ambos temas.

## Validación esperada

Completar el recorrido desde el registro con un correo sintético y el OTP de Mailpit hasta el feed. Comprobar recuperación de contraseña, reanudación al cerrar la app, restauración y cierre de sesión. Verificar el rechazo del dominio inválido y el acceso restringido antes de verificar el correo. Probar en Android tanto el modo claro como el oscuro, incluyendo teclado visible, texto ampliado y movimiento reducido.

Parte de las pantallas en `app/lib/features/auth/`, el tema en `app/lib/app/theme/` y la prueba existente `app/integration_test/android_flow_test.dart`. Consulta los [contratos y rutas](../contracts/modules.md), la [validación de Fase 0](../validation.md) y las [skills para M1](../../references/README.md#skills-para-m1).
