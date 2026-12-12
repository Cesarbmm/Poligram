# Validación de la Fase 0

Ejecución del 10 y 11 de diciembre de 2026 en Ecuador continental.

| Comprobación | Comando y resultado |
| --- | --- |
| Toolchain | `flutter doctor -v` confirmó Flutter 3.50.2, Dart 3.14.2, Temurin 21.0.12.1, Android SDK y licencias. El soporte de aplicaciones Windows indica falta de Visual Studio. |
| Docker | `docker info` confirmó Engine 29.10.1. El cliente instalado reportó 29.4.1. `docker inspect` confirmó bindings en 127.0.0.1 después de ajustar el arranque Windows. |
| Migraciones | `node scripts/poligram.mjs start` aplicó las cuatro migraciones en una instancia limpia. |
| PostgreSQL | `node scripts/poligram.mjs test backend` pasó 12 pruebas pgTAP sobre catálogos, buckets, RLS y publicación Realtime. La suite completa terminó con código 0 y eliminó su instancia desechable. |
| Flutter | `dart format lib test integration_test`, `flutter analyze --no-pub` y `flutter test --no-pub`. Análisis sin incidencias y seis pruebas de unidad y widgets aprobadas. |
| Seed | Dos cargas consecutivas en la instancia desechable mantuvieron 120 cuentas, 300 amistades aceptadas, 200 publicaciones, 12 comunidades, 30 eventos, 500 mensajes y 24 artículos. |
| Auth y RLS | Registro, correo OTP real, dominio inválido, sesión sin verificar, perfil incompleto, nickname duplicado, intereses persistidos, recuperación de contraseña y escritura ajena se comprobaron con clientes Auth. |
| Storage y Realtime | Subida, descarga, MIME no admitido, lectura de imagen privada ajena, entrega de un mensaje a dos participantes y exclusión de un tercero verificados. También pasaron la aceptación paralela de amistad y la disputa por el último cupo de un evento. |
| Persistencia Docker | Tras `stop` y `start` se verificaron la misma identidad Auth y el mismo contenido de PostgreSQL y Storage. Se comprobó en desarrollo y en la suite desechable. |
| APK | `node scripts/poligram.mjs apk emulator` compiló `poligram-debug.apk`. `apksigner verify -v` confirmó firma v2 y `aapt dump badging` confirmó paquete `ec.poligram.app.dev`, API mínima 26 y target 36. |
| Android | `adb install -r` instaló el APK en `Poligram_API_36`. Se recorrieron registro, OTP, datos académicos, intereses, las cinco pestañas, el cambio de tema y el cierre de sesión. La sesión se restauró después de `adb shell am force-stop ec.poligram.app.dev` y reapertura. PostgreSQL confirmó la cuenta verificada con onboarding completo y su interés seleccionado. |
| Integración Android | `flutter test integration_test/android_flow_test.dart --no-pub -d emulator-5556`, con configuración local y cuenta del seed, validó el login por contraseña y la selección de cada una de las cinco pestañas. Resultado 1 prueba aprobada y código 0. |

El arranque con Docker Desktop requirió publicar explícitamente en loopback. El build Android requirió el NDK fijado y el ajuste de Gradle para la ruta con tilde. El AVD Pixel original pidió 4096 MiB de memoria comprometida y no arrancó con la memoria disponible. Se preparó un AVD AOSP API 36 de menor consumo para las comprobaciones de dispositivo.

El primer arranque Android reveló que el SDK de Auth repite sus eventos al suscribirse. La suscripción se movió a un provider persistente y la prueba de navegación reproduce ese comportamiento.

Para ejecutar la prueba instrumentada se usó una copia temporal con ruta ASCII y cachés separadas, debido al manejo de rutas con tilde de `aapt` y Kotlin en Windows. Flutter intentó desinstalar el namespace `ec.poligram.poligram` al finalizar y ADB devolvió `DELETE_FAILED_INTERNAL_ERROR`. La variante debug instalada usa `ec.poligram.app.dev`.

El APK y las seis capturas originales del emulador están en `artifacts/android/`. El SHA-256 del APK entregado es `6a6ef177bb7943d25e3db9dd078e85b3c29b2c131ef886371a6fbc412878fc5c`.

La CLI 3.6.0 arrancó PostgreSQL 17.12.0.006, GoTrue 2.199.0, PostgREST 16.7, Storage API 1.106.5, Realtime 2.190.3, Studio 2026.12.07-sha-9140cc7, Postgres Meta 1.1.1, Mailpit 1.31.3 y Kong 2.8.1.
