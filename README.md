# Poligram

Red social para la comunidad estudiantil de la Escuela Politécnica Nacional. La base de `main` integra acceso institucional por OTP y onboarding (M1), Inicio y publicaciones (M2), perfiles, amistades y exploración (M3). Consulta el [flujo de trabajo del equipo](GUIA_EQUIPO.md#7-git-y-colaboración) para continuar con M4 y M5.

Para incorporarte al equipo, sigue la [guía técnica de onboarding](GUIA_EQUIPO.md).

## Herramientas

| Herramienta | Versión fijada |
| --- | --- |
| Flutter y Dart incluido | 3.50.2 y 3.14.2 |
| JDK | Temurin 21.0.12.1 |
| Android | compile/target 36, mínimo 26, Platform Tools 37.0.3 en la verificación |
| Herramientas nativas Android | NDK 28.2.13676358 y CMake 3.22.1 |
| Gradle, AGP y Kotlin | 9.5.0, 9.3.1 y 2.4.20 |
| Node | 24.14.1 |
| Supabase CLI y PostgreSQL | 3.6.0 y 17.12.0.006 |
| Docker | Docker Desktop o Docker Engine local |

Instala [Flutter 3.50.2](https://docs.flutter.dev/install/archive), [Temurin 21](https://adoptium.net/temurin/releases/?version=21), [Android Studio y Command-line Tools](https://developer.android.com/studio#command-line-tools-only), [Node 24.14.1](https://nodejs.org/download/release/v24.14.1/), [Supabase CLI 3.6.0](https://github.com/supabase/cli/releases/tag/v3.6.0) y [Docker](https://docs.docker.com/get-started/get-docker/). Coloca Flutter antes de cualquier Dart independiente en `PATH`. En Android Studio instala Android SDK Platform 36 y Build Tools 36, crea un AVD Android y revisa las licencias desde `flutter doctor --android-licenses`. Los scripts admiten `POLIGRAM_FLUTTER_ROOT` y `POLIGRAM_SUPABASE_CLI` para localizar instalaciones fuera de `PATH`.

## Ejecutar localmente

Ejecuta los comandos desde la raíz del repositorio con Docker y un emulador Android iniciados. Usa el serial del emulador que devuelve `adb devices`.

```powershell
powershell -ExecutionPolicy Bypass -File ./scripts/poligram.ps1 setup
powershell -ExecutionPolicy Bypass -File ./scripts/poligram.ps1 start
powershell -ExecutionPolicy Bypass -File ./scripts/poligram.ps1 seed
powershell -ExecutionPolicy Bypass -File ./scripts/poligram.ps1 run emulator emulator-5554
```

```bash
bash scripts/poligram.sh setup
bash scripts/poligram.sh start
bash scripts/poligram.sh seed
bash scripts/poligram.sh run emulator emulator-5554
```

API y Realtime están en el puerto **54321**, PostgreSQL en **54322**, Studio en **54323** y Mailpit en **54324**. Abre Studio y Mailpit desde el host usando `127.0.0.1`. Flutter mapea al emulador mediante `10.0.2.2`. Para Android por USB, ejecuta `run usb SERIAL` con el serial de `adb devices`. El script configura ADB reverse. `run host` usa `127.0.0.1` para herramientas de host. La configuración de depuración permite HTTP únicamente hacia hosts locales previstos. Las compilaciones de distribución requieren HTTPS.

Para pasar configuración manualmente, usa `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY` con `--dart-define`. El wrapper obtiene ambos valores con `supabase status` y solo entrega la clave publicable a Flutter. `.env.example` describe las variables.

### Correo y cuentas de prueba

Registra un correo sintético como `poligram-manual-001@epn.edu.ec` y usa el código de Mailpit. Las cuentas de prueba precargadas usan una contraseña generada en `.local/fixture-credentials.json`. El archivo está excluido de Git. Los correos de alta y recuperación se capturan localmente.

| Cuenta | Escenario |
| --- | --- |
| `poligram-fixture-001@epn.edu.ec` | Verificada con onboarding pendiente |
| `poligram-fixture-002@epn.edu.ec` | Deportes |
| `poligram-fixture-003@epn.edu.ec` | Amistades en común |
| `poligram-fixture-004@epn.edu.ec` | Dueño de comunidad |
| `poligram-fixture-005@epn.edu.ec` | Bloqueos |

## Comandos de desarrollo

Usa el mismo prefijo PowerShell o Bash de los ejemplos.

| Comando | Efecto |
| --- | --- |
| `start` | Inicia el stack y verifica las interfaces de escucha |
| `stop` | Detiene el stack y conserva datos |
| `migrate` | Aplica migraciones pendientes en local |
| `seed` | Carga o repite datos sintéticos en el stack local |
| `test` | Ejecuta análisis y pruebas Flutter de escritorio |
| `test backend` | Crea un stack desechable en 55320–55324, prueba y elimina sus volúmenes |
| `apk emulator` | Compila APK debug para el backend local del emulador |
| `apk usb` | Compila el APK debug para teléfono. Con el backend iniciado y el teléfono conectado, ejecuta `adb -d reverse tcp:54321 tcp:54321` y luego `adb -d install -r app/build/app/outputs/flutter-apk/app-debug.apk`. Repite el reenvío al reconectar. |
| `reset` | Solicita confirmación y reinicia los datos de este proyecto |

En Windows, el arranque compila con Windows PowerShell un adaptador local para que Docker Desktop publique los servicios en loopback. En Bash sobre Windows usa Docker y Windows PowerShell en `PATH` si ejecutas Node para Windows.

Para ejecutar las pruebas de Android, inicia y siembra el stack. Ejecuta desde `app/`.

```bash
flutter test integration_test/android_flow_test.dart --no-uninstall -d emulator-5554 \
  --dart-define=SUPABASE_URL=http://10.0.2.2:54321 \
  --dart-define=SUPABASE_PUBLISHABLE_KEY="$POLIGRAM_PUBLIC_KEY"
```

Obtén `POLIGRAM_PUBLIC_KEY` de `supabase status -o json`. Cuando la prueba muestre `POLIGRAM_M1_PASSWORD_INPUT_READY`, introduce la contraseña del seed en el campo enfocado del emulador. La prueba la recibe por teclado para mantenerla fuera del APK. Usa un emulador de pruebas. `--no-uninstall` conserva los datos locales al terminar. Vuelve a compilar el APK normal con el wrapper y luego instálalo con `adb -s emulator-5554 install -r app/build/app/outputs/flutter-apk/app-debug.apk`.

## Documentación

- [Arquitectura y responsables](docs/architecture/overview.md)
- [Modelo relacional](docs/architecture/data-model.md)
- [Contratos y rutas](docs/contracts/modules.md)
- [Referencias y skills](references/README.md)
- [Validación de la Fase 0](docs/validation.md)
- [Alcance de M1](docs/tasks/M1-auth-onboarding.md) y [cambios y validación local](docs/m1.md)
- [M2 · Inicio y publicaciones](docs/m2.md)
- [M3 · Perfil, amistades y exploración](docs/m3.md)
