# Arquitectura y propietarios

La app Android compone las rutas, el tema y los providers compartidos en `app/lib/app`. Cada módulo implementa pantallas y repositorios propios. Los RPC y RLS aplican los contratos aun si un cliente evita la navegación Flutter.

| Integrante | Módulos | Responsabilidad |
| --- | --- | --- |
| 1 | App, core, shared, auth, infraestructura | Sesión, onboarding, catálogo, navegación, tema, CI y migraciones compartidas |
| 2 | Feed | Publicaciones, fotos, creación, encuestas, comentarios, reacciones y guardados |
| 3 | Social y perfil | Perfiles, descubrimiento, amistades, bloqueos y recomendaciones |
| 4 | Comunidades | Membresías, roles, agenda, deportes, cupos y marketplace |
| 5 | Mensajería y notificaciones | Chats, solicitudes de conversación, fotos, suscripciones y avisos |

Los contratos entre módulos usan UUID y modelos inmutables. El feed usa identidades, intereses y eventos a través del repositorio y de los permisos SQL. Social depende de identidad, amistades y membresías. Mensajería puede referenciar publicaciones o eventos y preserva la audiencia de esas entidades. Feed, comunidades y mensajería pueden producir notificaciones mediante futuras operaciones transaccionales. Los informes de moderación requieren un flujo futuro de administración.

## Git y revisiones

`main` aloja versiones estables y `develop` integración. Usa ramas breves `feat/*`, `fix/*` y `hotfix/*` desde main para urgencias. Integra un hotfix también a develop. Usa Conventional Commits, por ejemplo `feat(auth): verificar correo institucional`.

En GitHub configura reglas para main y develop con PR obligatorio, al menos una aprobación del responsable, resolución de conversaciones y los checks `Flutter` y `Supabase`. Bloquea force push y borrado de ramas protegidas. Agrega `.github/CODEOWNERS` con los handles reales antes de habilitar aprobación obligatoria de propietarios. La matriz anterior y la plantilla de PR definen la revisión mientras se configuran las identidades.

Usa nombres de migración UTC `YYYYMMDDHHMMSS_descripcion.sql`. Coordina cambios a tablas, tipos y RPC compartidos con el dueño y los consumidores. Las migraciones fusionadas se corrigen con una migración posterior.

## Infraestructura

Supabase CLI administra Auth, PostgreSQL, PostgREST, Storage, Realtime, Studio y Mailpit. Los scripts seleccionan una red Docker local y verifican los bindings. En Windows, el arranque antepone un ejecutable local que añade `127.0.0.1` a las publicaciones Docker de la CLI. Ese ejecutable se genera desde código versionado y solo participa en dicho comando.
