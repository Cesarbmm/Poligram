# Poligram — Guía técnica de incorporación al equipo

**Fase 1: desarrollo modular · Escuela Politécnica Nacional · 11 de diciembre de 2026**

## 1. Objetivo y estado del proyecto

Poligram es una red social estudiantil exclusiva para la comunidad EPN, orientada a descubrir personas, organizar actividades y participar en comunidades universitarias. Los eventos y las comunidades especializadas facilitan la participación en actividades universitarias.

La Fase 0 entrega autenticación institucional por OTP local, onboarding reanudable, persistencia de sesión, navegación principal, temas claro/oscuro, feed y descubrimiento básicos, contratos de módulos, esquema PostgreSQL, RLS, Storage privado, Realtime y datos sintéticos. Cada integrante verifica su módulo sobre la [base validada en la Fase 0](docs/validation.md).

## 2. Entorno común

Instala Git y las [versiones fijadas en el README](README.md#herramientas). Coordina posibles actualizaciones con el equipo. En Windows, clona en una ruta corta sin tildes, como `C:\dev\Poligram`, para evitar los problemas registrados durante la validación. Si dispones de poca memoria, usa un AVD ligero o un teléfono por USB.

## 3. Primera ejecución (Windows)

Clona la base de integración y comprueba que Flutter y ADB detecten tu dispositivo.

```powershell
git clone https://github.com/Cesarbmm/Poligram.git
cd Poligram
git switch main
flutter doctor -v
adb devices
```

Inicia Docker y sigue los [comandos de ejecución local en PowerShell o Bash](README.md#ejecutar-localmente). Sustituye el serial de ejemplo por el de `adb devices`. Si usas un teléfono USB, autoriza la depuración y ejecuta `run usb SERIAL` con el mismo script.

### Backend y cuentas

Prueba el registro con las [cuentas sintéticas y Mailpit](README.md#correo-y-cuentas-de-prueba). Conserva `.local/fixture-credentials.json` solo en tu equipo y usa Mailpit como servicio de correo del stack de desarrollo.

## 4. Rutina diaria y persistencia

Usa `start` y `stop` para conservar tus datos. Consulta los [comandos de desarrollo](README.md#comandos-de-desarrollo) para migraciones y pruebas. Reserva `reset` para reinicios deliberados del entorno local.

Cada integrante utiliza su propia base de datos y almacenamiento local. Las cinco bases no se sincronizan por Git. Para probar un chat o una reserva concurrente, conectar dos clientes a una misma instancia local (por ejemplo dos emuladores o emulador y teléfono USB). No exponer Supabase local a Internet ni deshabilitar RLS para facilitar las pruebas.

## 5. Arquitectura y documentación de referencia

Frontend: Flutter, Dart, Material 3, Riverpod y GoRouter. Backend: Supabase local mediante Docker, PostgreSQL, Auth, Storage privado y Realtime. El patrón es feature-first con MVVM, servicios y repositorios; las pantallas no acceden directamente a Supabase.

Antes de escribir código, lee las [reglas del repositorio](AGENTS.md), la [arquitectura](docs/architecture/overview.md), el [modelo de datos](docs/architecture/data-model.md) y los [contratos y rutas](docs/contracts/modules.md).

Cada módulo conserva sus modelos específicos, repositorios y pantallas dentro de su feature. Los contratos comunes, tema, navegación y cliente de Supabase deben reutilizarse. Cualquier cambio transversal se acuerda con integración. Las migraciones se versionan en `supabase/migrations/`; no se modifican migraciones ya integradas ni se trasladan cambios manuales de Studio sin SQL versionado.

## 6. Distribución del equipo

El equipo coordina la asignación nominal. Cada responsable implementa UI, repositorios, operaciones de backend, políticas de acceso y pruebas de su dominio.

### M1 — Autenticación, onboarding e integración

**Base existente:** login, OTP local, perfil académico, nickname, intereses y restauración de sesión.

**Tareas:** estabilizar los flujos existentes; mejorar diseño de acceso y registro; hacer accesible y rápida la selección de intereses; revisar catálogo académico; probar recuperación, estados de error y navegación protegida; mantener tema, componentes, CI, scripts y contratos comunes. Coordinar cambios de esquema y revisiones. El login sigue siendo por correo y contraseña; el nickname es identidad social buscable.

**Aceptación:** registro completo, OTP desde Mailpit, datos persistentes, sesión restaurada, usuario no verificado sin acceso a datos protegidos y onboarding reanudable. No sustituir el flujo real por una simulación.

### M2 — Feed y publicaciones

**Ámbito:** Inicio (Para ti / Amigos), publicaciones de texto y fotos, comentarios, reacciones, guardados, encuestas y creación de contenido general. Renderizar tarjetas de eventos y artículos mediante los contratos de M4; no duplicar su lógica de creación o reserva.

**Orden:** publicaciones y paginación; interacciones; formularios y multimedia; encuestas y contenido compartido si el tiempo lo permite. El feed debe distinguir permisos de visibilidad y etiquetas de recomendación. Mantener el ranking inicial acordado y usar repositorios existentes.

**Aceptación:** una publicación creada aparece tras reiniciar la app; otros usuarios autorizados pueden consultarla e interactuar; usuarios no autorizados no acceden a ella ni a sus imágenes. El feed muestra estados vacíos, errores y carga.

### M3 — Perfil, amistades y exploración

Consulta el [recorrido de M3 y sus pruebas](docs/m3.md).

**Ámbito:** perfil propio y ajeno, avatar, portada, biografía, edición, privacidad, solicitudes de amistad, bloqueos, filtros y recomendaciones por grafo social.

**Orden:** perfil básico persistente; solicitudes y bloqueos; exploración; perfil multimedia y actividad temporal. Reutilizar el recomendador inicial de Jaccard y amistades comunes, verificando exclusiones y razones explicables. No introducir ML ni una base de grafos adicional.

**Aceptación:** los cambios de perfil persisten; un usuario no puede editar otro perfil; los bloqueos eliminan contactos del descubrimiento y restringen interacción; los eventos compartidos concluidos salen de actividad destacada sin borrar fotos o recuerdos propios.

### M4 — Comunidades, eventos y marketplace

**Ámbito:** comunidades, miembros y roles; eventos, asistencia y cupos; marketplace y Mis planes. El módulo proporciona los formularios y operaciones especializados que invocan Crear y Feed.

**Orden prioritario:** comunidades y membresías; eventos deportivos con cupos, horario y lugar; marketplace básico (foto, título, precio, disponibilidad y contacto); reutilizar eventos y publicaciones para lectura, música y grupos académicos. Votaciones avanzadas, lista de espera y personalizaciones adicionales son opcionales tras completar el núcleo.

**Aceptación:** los miembros autorizados pueden participar; dos usuarios no pueden ocupar simultáneamente el último cupo; los eventos finalizados se archivan según estado y fecha; los anuncios vendidos pierden visibilidad activa. No procesar pagos ni crear una aplicación distinta por tipo de comunidad.

### M5 — Mensajería y notificaciones

**Ámbito:** bandeja de conversaciones, solicitudes de chat, chat privado y grupal, texto, fotografías, referencias a contenido y notificaciones internas. Reutilizar relaciones de M3 y membresías de M4.

**Orden:** chat de texto persistente entre dos clientes; Realtime y reconexión; no leídos, solicitudes y chat de comunidad; imágenes y notificaciones internas. Límite inicial: 4.000 caracteres y fotos JPEG/PNG/WebP de hasta 5 MiB. Sin llamadas, audio, video, archivos arbitrarios ni push en esta fase.

**Aceptación:** mensajes y fotos sobreviven a reinicios; el receptor autorizado recibe cambios; un tercero no puede leer ni escribir en la conversación; bloqueos y restricciones se aplican en el servidor; los reintentos no duplican mensajes.

### Contratos entre responsables

| Recurso | Propietario | Consumidores |
|---|---|---|
| Sesión, temas y catálogo académico | M1 | Todos |
| Publicaciones, comentarios y reacciones | M2 | Feed, perfil, comunidades |
| Perfiles, amistades y bloqueos | M3 | Todos |
| Comunidades, eventos, cupos y artículos | M4 | Feed, perfil, chat |
| Conversaciones y notificaciones | M5 | Todos |

Ningún módulo debe importar vistas internas de otro para obtener datos. Los contratos compartidos se modifican con acuerdo de los propietarios implicados.

M1, M2 y M3 ya están en `main`. Si tu base local es anterior, inicia el stack con `start` y ejecuta `migrate` con el mismo wrapper antes de abrir la app. Conserva los datos existentes.

- M4 puede ampliar Comunidad y Mis planes a partir de `CommunityEventsRepository`. M2 ya ofrece creación, detalle y reserva de eventos y referencias a artículos. Coordina los cambios de ese contrato y comprueba el efecto en Inicio y en la actividad de Perfil.
- M5 puede conectar Mensajes y Notificaciones con los contratos de conversaciones y Realtime. Aplica los bloqueos de M3, comprueba las membresías de M4 y vuelve a validar la audiencia de las referencias antes de mostrar contenido o firmar imágenes.

## 7. Git y colaboración

`main` es la base estable. Cada integrante conserva su rama después de integrar.

| Módulo | Rama |
| --- | --- |
| M1 | `feat/auth-onboarding` |
| M2 | `feat/m2-armonia-visual` |
| M3 | `feat/m3-perfil-social` |
| M4 | `feat/m4-comunidades-eventos-marketplace` |
| M5 | `feat/m5-mensajeria-notificaciones` |

Para actualizar M4 desde un árbol limpio, usa el siguiente flujo. En los demás módulos, sustituye el nombre de rama. Si hay cambios locales, guárdalos antes de cambiar de rama.

```bash
git fetch origin
git switch feat/m4-comunidades-eventos-marketplace
git merge --ff-only origin/feat/m4-comunidades-eventos-marketplace
git merge origin/main
# Implementar, probar y revisar cambios
git status
git add <archivos_de_la_tarea>
git commit -m "feat(communities): listar comunidades visibles"
git push origin HEAD
```

Abre un Pull Request hacia `main`, solicita revisión al propietario y espera los checks Flutter y Supabase. Para cambios compartidos incluye a M1 y a los consumidores. Usa merge conservando los commits de cada rama. Si el avance rápido falla, revisa las divergencias con el responsable. Evita push directo a main y force push. Comprueba las protecciones en GitHub. Mantén el lockfile en Git y excluye APK, cachés, volúmenes, secretos y datos reales.

## 8. Criterios de UI/UX y seguridad comunes

Usar el tema aprobado: azul #193C8C, rojo #DC3545, dorado #D4A74D, blanco hueso #FAF9F6 y negro cálido #121316, con tokens claro/oscuro ya centralizados. No introducir colores directos en las vistas. Mantener las cinco secciones Inicio, Explorar, Crear, Comunidad y Perfil. Mensajes y notificaciones desde Inicio. Diseñar con jerarquía, controles de 48 dp, adaptación a teclado y pantallas pequeñas, escalado de texto, contraste y estados accesibles. No sustituir funcionalidades reales por botones sin comportamiento.

Utilizar RLS y permisos mínimos, buckets privados, consultas paginadas y validación de entradas/archivos. No revelar correos institucionales en perfiles, usar datos sintéticos y aplicar bloqueos. Los cambios de permisos deben incluir pruebas negativas. La verificación local de correo no acredita matrícula vigente ni constituye integración oficial EPN.

## 9. Definición de terminado y primera integración

Una tarea está terminada cuando cumple su criterio de aceptación, persiste datos, pasa las pruebas relevantes, respeta seguridad y funciona en ambos temas. Su PR debe ser revisado e integrado en `main`. Verificar formato, análisis, pruebas y migraciones con los scripts existentes. Adjuntar evidencia breve de la interacción y de una prueba negativa relevante. No declarar funcionalidad terminada si solo existe una pantalla o un contrato.

Primer hito común: dos usuarios autenticados contra la misma instancia pueden crear una publicación, descubrirse, participar en una comunidad y evento, y conversar; sus datos persisten después de reiniciar la aplicación. Hito previo obligatorio: al menos un segundo integrante debe reproducir el setup y arrancar el proyecto desde un clon limpio usando su propio entorno local.

## 10. Fuera del alcance inicial

Publicidad real, pagos, llamadas, video/audio en chat, IA generativa, recomendadores de ML, notificaciones push, integración oficial de credenciales, botón de pánico y expansión interuniversitaria. No desplegar el stack local de desarrollo como producción. Antes de usuarios reales, revisar privacidad, moderación, seguridad de sesiones, correo de producción y cumplimiento aplicable.
