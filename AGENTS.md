# Poligram

Poligram es una red social para la comunidad estudiantil de la EPN. La fase 0 tiene Android como plataforma, un backend Supabase local y un único recorrido completo de acceso y onboarding. Usa español de Ecuador en la interfaz.

## Arquitectura y diseño

- Usa módulos feature-first. Las pantallas delegan en ViewModels Riverpod, los ViewModels en interfaces de repositorio y las implementaciones en servicios o clientes de datos. Una vista de otro módulo nunca es una dependencia.
- Comparte contratos y modelos inmutables únicamente cuando tienen consumidores distintos. Los DTO de Supabase viven en la capa de datos. Añade casos de uso cuando exista lógica reutilizable o compleja.
- Usa GoRouter y sus ramas persistentes. Mantén estados de carga, recuperación, sesión y onboarding separados.
- Usa los tokens Material 3, tipografía del sistema, escalado de texto, contraste y áreas táctiles de 48 dp. Usa los recursos de marca identificados en `references/README.md`.
- Usa instantes UTC en datos y presenta fechas en `America/Guayaquil`. Las publicaciones y las actividades tienen reglas de vigencia distintas.

## Datos y seguridad

- Aplica RLS y privilegios mínimos al crear una tabla. Las funciones con privilegios definen `search_path`, limitan `EXECUTE`, obtienen la identidad de `auth.uid()` y verifican la audiencia en el servidor.
- Mantén correos en Auth y credenciales de servicio en procesos locales autorizados. Usa claves publicables en Flutter y el almacén seguro para la sesión. Respeta bloqueos, suspensiones y pertenencia antes de consultar recomendaciones o generar enlaces de Storage.
- Mantén buckets privados y vincula cada objeto a su entidad. Usa JPEG, PNG o WebP con límite de 5 MiB. Valida tamaño y tipo antes de subir y aplica el límite y la allowlist en Storage.
- Usa migraciones SQL incrementales, ordenadas en UTC. Prueba cambios desde una base desechable y actualiza ERD, políticas y contratos en el mismo PR. Las operaciones de cupos y amistades requieren transacciones y cobertura de concurrencia.
- Arranca con `scripts/poligram.ps1 start` o `bash scripts/poligram.sh start`. El wrapper comprueba que los puertos se publiquen en loopback. Usa Mailpit y datos sintéticos en pruebas.

## Trabajo en equipo

- Integra cambios validados mediante PR desde la rama de cada integrante hacia `main`. Consulta la tabla de ramas en `GUIA_EQUIPO.md`. Conserva el historial compartido.
- Usa Conventional Commits y requiere revisión del propietario afectado. En cambios de contratos, migraciones o componentes compartidos, solicita también revisión al integrante 1 y a los consumidores.
- Ejecuta formato, análisis, pruebas Flutter y comprobaciones de backend pertinentes antes de integrar. Documenta comprobaciones bloqueadas con su error real.
- Conserva el PDF y ZIP originales. Los originales, artefactos generados, credenciales y archivos locales quedan fuera del seguimiento de Git.
- Aplica las skills oficiales de Flutter revisadas en el commit `ff6d472ee66dbed566c4500edee460c94fde0a02`. En Poligram se usa Riverpod para estado e inyección y se conserva el patrón MVVM con repositorios del material oficial. Los detalles y enlaces están en `references/README.md`.
