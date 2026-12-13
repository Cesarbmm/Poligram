# Referencias de Fase 0

El PDF y ZIP originales están en `resources/`, que Git ignora. El PDF contiene el enlace al APK del prototipo. Del ZIP se consultaron el recorrido descrito en `LEEME.md`, las pantallas de acceso y onboarding, la navegación y el sistema visual. Las variantes del logotipo y el monograma se copiaron desde `app/src/main/res/drawable-nodpi` a `app/assets/brand`. El monograma funciona también como imagen sintética para validar Storage.

| Archivo original | SHA-256 |
| --- | --- |
| `PoliGram_Link del prototipo.pdf` | `7694c29735e6841c63bd8c705ddae56d72369c97b65e382e4b5ada6e4ccb539f` |
| `Poligram-Android-final-final.zip` | `c68d6849baa4894f0322a2475421c741401f19589184ea2b79fc712f917cfb7a` |

## Recursos de M1

Para M1 se reutilizaron sin modificar los retratos ficticios `student_portraits.png` del ZIP en `app/assets/brand/student-portraits.png`. El widget `Portrait` selecciona cada retrato en la cuadrícula de 3 × 2.

La segunda iteración parte de `resources/IDEALOGOS.jpeg` y `resources/buho.png`. Los [SVG](../app/brand/orbit/) definen los trazos del logotipo y el isotipo. Flutter usa exportaciones PNG de alta resolución y Android incluye un vector animado desde API 31. Las [cuatro poses](../app/assets/mascot/) se extrajeron por regiones conectadas del canal alfa, lo que permite conservar las puntas de las alas aunque se crucen los rectángulos de recorte. Véanse las [notas de M1](../docs/m1.md) para fuentes y licencias.

## Catálogo EPN

La [oferta de tercer nivel](https://www.epn.edu.ec/oferta-de-grado/) enumera 24 programas de grado, cuatro tecnológicos presenciales y dos duales. La [admisión 2026-B](https://www.epn.edu.ec/admision-tercer-nivel/) señala 24 de grado y cuatro tecnológicos para ese periodo. Usamos las adscripciones de la tabla 4 del [informe institucional](https://www.epn.edu.ec/wp-content/uploads/2026/04/Informe_narrativo_EPN_final.pdf#page=18) y la [oferta de ESFOT](https://esfot.epn.edu.ec/). Las carreras duales permanecen elegibles en el onboarding y tienen `admission_2026_b = false`. Verificar el control del correo institucional es independiente de la acreditación oficial de matrícula.

Para M1 se tomaron las duraciones de las [fichas de grado y tecnología](https://www.epn.edu.ec/oferta-de-grado/), incluidas [Ciencia de Datos e IA](https://www.epn.edu.ec/ciencias-de-datos-e-inteligencia-artificial/), [Administración](https://www.epn.edu.ec/licenciatura-administracion-de-empresas/) y [Procesamiento de Alimentos](https://www.epn.edu.ec/procesamiento-de-alimentos/). El nivel extra se habilita por carrera con respaldo de mallas previas de [Agroindustria](https://webhistorico.epn.edu.ec/wp-content/uploads/2019/08/malla_curricular_agroindustria_12-2016.pdf), [Geología](https://webhistorico.epn.edu.ec/wp-content/uploads/2017/08/Geologia_malla.pdf), [Ambiental](https://webhistorico.epn.edu.ec/wp-content/uploads/2006/09/malla_ambiental_2016.pdf), [Mecánica](https://www.epn.edu.ec/wp-content/uploads/2019/07/MALLA-CURRICULAR-ING-MECANICA.pdf), [Software](https://webhistorico.epn.edu.ec/wp-content/uploads/2019/08/MallaCurricularIngenieriaSoftware.pdf) y [Tecnologías de la Información](https://www.epn.edu.ec/wp-content/uploads/2019/08/Malla-Curricular-Tecnologias-de-la-Informaci%C3%B3n.pdf). Las afinidades temáticas son propuestas de producto editables.

## Skills y convenciones

Se revisaron las skills oficiales `flutter-apply-architecture-best-practices`, `flutter-setup-declarative-routing`, `flutter-build-responsive-layout`, `flutter-add-widget-test` y `flutter-add-integration-test`. La arquitectura, rutas persistentes, diseño adaptable y pruebas adoptan esas convenciones. Las dependencias y el estado se resuelven con Riverpod según el stack aprobado. [Flutter Agent Plugins, revisión utilizada](https://github.com/flutter/agent-plugins/tree/ff6d472ee66dbed566c4500edee460c94fde0a02/skills)

Se consultó también `supabase-postgres-best-practices` v1.1.1 para índices, RLS y control de concurrencia. [Supabase Agent Skills](https://github.com/supabase/agent-skills)

- [Arquitectura Flutter](https://docs.flutter.dev/app-architecture) · [Flutter UI](https://docs.flutter.dev/ui) · [Effective Dart](https://dart.dev/effective-dart)
- [Riverpod](https://riverpod.dev/) · [GoRouter](https://pub.dev/packages/go_router)
- [Supabase local](https://supabase.com/docs/guides/local-development) · [Flutter con Supabase](https://supabase.com/docs/guides/getting-started/quickstarts/flutter)

## Skills para M1

Abre una nueva sesión de Codex para que detecte las skills instaladas. Invócalas con `$` seguido de su nombre. Por ejemplo, combina `$poligram-flutter-mobile-ui` para diseño, movimiento y accesibilidad con `$flutter-add-integration-test` para el recorrido en Android.

| Skills | Uso en Poligram | Procedencia |
| --- | --- | --- |
| `flutter-apply-architecture-best-practices`, `flutter-setup-declarative-routing`, `dart-run-static-analysis` | MVVM con Riverpod, GoRouter y análisis Dart | [Flutter Agent Plugins](https://github.com/flutter/agent-plugins/tree/ff6d472ee66dbed566c4500edee460c94fde0a02/skills) |
| `flutter-build-responsive-layout`, `flutter-add-widget-test`, `flutter-add-integration-test` | Diseño adaptable, pruebas de widgets y recorrido funcional en Android | [Flutter Agent Plugins](https://github.com/flutter/agent-plugins/tree/ff6d472ee66dbed566c4500edee460c94fde0a02/skills) |
| `supabase`, `supabase-postgres-best-practices` | Auth, OTP, sesión, RLS y PostgreSQL en el stack local | [Supabase Agent Skills](https://github.com/supabase/agent-skills/tree/c9be0e931b7930f7d02126d04774d904c381e7d7/skills) |
| `poligram-flutter-mobile-ui` | Material 3, tema Poligram, teclado, accesibilidad y microinteracciones | Skill local basada en [Material en Flutter](https://docs.flutter.dev/ui/design/material), [animaciones](https://docs.flutter.dev/ui/animations) y [accesibilidad](https://docs.flutter.dev/ui/accessibility) |
| `hci-ux-auditor` | Evaluación de tareas, estados y fricción de uso en móvil | Skill local existente |

Las skills complementan las [reglas de arquitectura de Poligram](../AGENTS.md). Para pruebas funcionales, usa la [configuración Android del README](../README.md#comandos-de-desarrollo) y una instancia local con datos sintéticos.
