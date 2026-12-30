# Datos y visibilidad

Todas las entidades usan UUID, sus claves externas son explícitas y el historial temporal usa `timestamptz`. Las asociaciones tienen claves compuestas donde su pertenencia forma parte de la identidad. Los campos y tipos completos viven en las migraciones.

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : habilita
  PROFILES ||--|| PROFILE_SETTINGS : configura
  ACADEMIC_UNITS ||--o{ CAREERS : agrupa
  CAREERS ||--o{ PROFILES : identifica
  CAREERS ||--o{ CAREER_INTERESTS : sugiere
  INTERESTS ||--o{ CAREER_INTERESTS : ordena
  PROFILES ||--o{ USER_INTERESTS : elige
  INTERESTS ||--o{ USER_INTERESTS : clasifica
  PROFILES ||--o{ FRIENDSHIPS : solicita_o_recibe
  PROFILES ||--o{ USER_BLOCKS : bloquea_o_recibe
  PROFILES ||--o{ POSTS : publica
  POSTS ||--o{ POST_MEDIA : adjunta
  POSTS ||--o{ POST_TAGS : etiqueta
  INTERESTS ||--o{ POST_TAGS : vincula
  POSTS ||--o{ COMMENTS : recibe
  POSTS ||--o{ REACTIONS : recibe
  POSTS ||--o{ SAVED_POSTS : guarda
  POSTS ||--o| POLLS : incluye
  POLLS ||--o{ POLL_OPTIONS : ofrece
  POLL_OPTIONS ||--o{ POLL_VOTES : recibe
  PROFILES ||--o{ COMMUNITIES : administra
  COMMUNITIES ||--o{ COMMUNITY_MEMBERS : incorpora
  PROFILES ||--o{ COMMUNITY_MEMBERS : participa
  COMMUNITIES ||--o{ EVENTS : organiza
  EVENTS ||--o{ EVENT_PARTICIPANTS : registra
  EVENTS ||--o{ EVENT_MEDIA : adjunta
  EVENTS o|--o| POSTS : anuncia
  COMMUNITIES ||--o{ MARKETPLACE_LISTINGS : aloja
  MARKETPLACE_LISTINGS ||--o{ LISTING_MEDIA : adjunta
  POSTS ||--o| POST_LISTING_REFS : comparte
  MARKETPLACE_LISTINGS ||--o{ POST_LISTING_REFS : referencia
  CONVERSATIONS ||--o{ CONVERSATION_MEMBERS : admite
  PROFILES ||--o{ CONVERSATION_MEMBERS : participa
  CONVERSATION_MEMBERS ||--o{ MESSAGES : envía
  MESSAGES ||--o| MESSAGE_MEDIA : adjunta
  PROFILES ||--o{ NOTIFICATIONS : recibe
  PROFILES ||--o{ REPORTS : crea
  REPORTS ||--o{ MODERATION_ACTIONS : registra
```

| Dominio | Entidades y campos principales | Estados y visibilidad |
| --- | --- | --- |
| Identidad | `profiles(id, display_name, nickname, career_id, semester, bio, avatar_path, cover_path, status, onboarding_completed_at)`, `profile_settings(user_id, discoverable)` | `active` o `suspended`. Borrador propio verificable, perfil social para miembros activos. El correo permanece en Auth |
| Catálogo | `academic_units(id, code, name)`, `careers(id, unit_id, code, name, modality, admission_2026_b, level_count, previous_level_count)`, `career_interests(career_id, interest_id, weight)`, `interests(id, slug, name, category)`, `user_interests(user_id, interest_id)` | Catálogo para cuentas verificadas. Selecciones propias. Modalidad presencial o dual |
| Social | `friendships(user_low, user_high, requested_by, status, responded_at)`, `user_blocks(blocker_id, blocked_id)` | `pending`, `accepted`, `rejected`. Un par canónico por amistad y bloqueo dirigido con efecto para ambos sentidos |
| Feed | `posts(author_id, community_id, event_id, audience, body, published_at, removed_at)`, `post_media`, `post_tags(post_id, interest_id)`, `comments`, `reactions`, `saved_posts` | `institution`, `friends`, `self`, `community`. Retiro con fecha. Los hijos heredan la audiencia del post. Los guardados son privados. `post_listing_refs` exige además visibilidad del artículo y no copia sus datos |
| Encuestas | `polls(post_id, question, closes_at)`, `poll_options(poll_id, label, position)`, `poll_votes(poll_id, user_id, option_id)` | Voto propio ligado a opción de la misma encuesta y uno por usuario |
| Comunidades y eventos | `communities(owner_id, slug, kind, visibility)`, `community_members(community_id, user_id, role)`, `events(community_id, organizer_id, starts_at, ends_at, capacity, status)`, `event_participants`, `event_media` | Roles `owner`, `moderator`, `member`. Audiencia institucional o miembros. Eventos `scheduled`, `completed`, `cancelled` |
| Marketplace | `marketplace_listings(community_id, seller_id, title, description, price_cents, currency, status)`, `listing_media` | `available`, `reserved`, `sold`, `withdrawn`. USD. Hereda el acceso a su comunidad |
| Chats | `conversations(kind, direct_low, direct_high, title)`, `conversation_members`, `messages(conversation_id, sender_id, body, shared_post_id, shared_event_id, has_image)`, `message_media` | `direct` o `group`. Solo participantes. Los bloqueos cierran el directo y ocultan al remitente en grupos. Las referencias compartidas conservan sus permisos |
| Avisos y moderación | `notifications(user_id, actor_id, kind, read_at)`, `reports(reporter_id, …, status)`, `moderation_actions(report_id, moderator_id, action, reason)` | Avisos propios con destino autorizado. Un objetivo por reporte. Acciones de moderación reservadas |

Los metadatos multimedia registran contenedor por dominio, ruta única, MIME y bytes. Las tablas de perfiles representan las rutas de avatar y portada. La lectura del objeto sigue las políticas de su entidad. Los RPC usan un `search_path` vacío y reutilizan las funciones de permisos.

## Refinamiento de M2

La migración incremental `20261229120000_m2_refinement.sql` conserva el ERD existente y amplía la restricción de `reactions.kind` a los seis tipos actuales y dos valores históricos. No altera la clave única por usuario y publicación. Los recuentos de reacciones y asistentes son exclusivamente los visibles mediante RLS.

La pregunta de `polls.question` se valida de forma independiente del cuerpo del post; se mantienen las claves y la política de voto. El RPC de edición utiliza `auth.uid()`, exige acceso y autoría y actualiza únicamente `posts.body`. La publicación del evento usa las relaciones existentes entre EVENT, COMMUNITY y POST: el organizador pertenece a la comunidad, se comprueba la vigencia, y el evento y su anuncio se crean de forma atómica. No cambia la política de lectura ni la reserva existente.

La migración `20261229175100_m2_event_announcement.sql` preserva la comunidad de los anuncios de eventos públicos con audiencia institucional. La excepción a la restricción de audiencia solo se permite si existe un evento vinculado, cuya comunidad coincide por clave foránea. Las publicaciones ordinarias, la visibilidad de eventos privados y RLS conservan sus reglas.

## Disponibilidad del nickname

La migración `20261212210903_nickname_availability.sql` añade una consulta booleana sobre la clave única `profiles.nickname`. El RPC público es invocador. El auxiliar privado con privilegios y `search_path` vacío exige `private.is_verified()`, identifica al usuario mediante `auth.uid()` y no devuelve datos de otros perfiles. Solo `authenticated` recibe ejecución. No cambia la visibilidad de filas de perfiles.

## Nivel referencial opcional

La migración `20261212234910_optional_academic_level.sql` permite finalizar con nivel nulo. La migración `20261213042000_academic_catalog.sql` reserva el cero para Nivelación. Un disparador valida el nivel al insertar o cambiar la carrera o el nivel. El límite viene de la malla vigente o de la anterior documentada. Se conservan los pares históricos sin cambios. La carrera sigue siendo obligatoria y determina la unidad. Ninguno de los dos rankings filtra ni puntúa por nivel.

## Sugerencias académicas

La clave compuesta de `career_interests` evita duplicados. RLS permite solo lectura a cuentas autenticadas y verificadas. La asociación asigna a un interés un peso de 1 a 100 dentro de una carrera. Sirve para ordenar el catálogo. Solo `user_interests` proporciona intereses personales a Jaccard.

## Orden de recomendaciones

Personas pondera Jaccard de intereses (40 %), amigos en común (30 %), afinidad académica (15 %) y comunidades (15 %). Cada término está entre 0 y 1. La afinidad académica vale 1 para la misma carrera y 0,5 para la misma unidad. Se redistribuye el peso de las señales faltantes. Se excluyen el propio perfil, amistades y solicitudes pendientes, bloqueos, suspensiones y perfiles que desactivaron su descubrimiento.

Feed aplica la audiencia de cada publicación antes de puntuar. Usa Jaccard de etiquetas con intereses (50 %), recencia con vida media de 7 días (30 %) y cercanía (20 %). Si faltan intereses, redistribuye el peso sobre recencia y cercanía. Los posts vinculados con eventos concluidos o cancelados salen del ranking. Las publicaciones generales se siguen pudiendo consultar en su ruta de detalle.

## Perfil y relaciones de M3

`profiles.bio` guarda hasta 300 caracteres. `profile_settings.discoverable` controla la inclusión en Explorar y la enumeración de perfiles ajenos. La lectura puntual por UUID mediante `profile_by_id` preserva los enlaces de publicaciones y amistades. La visibilidad del perfil y de las fotos enlazadas exige que ambos usuarios estén activos y que ninguno haya bloqueado al otro. Las imágenes pendientes quedan restringidas a su titular.

`change_connection` serializa las escrituras sobre la clave canónica de `friendships` y los dos sentidos de `user_blocks`. Una solicitud rechazada solo puede reabrirse si la inicia quien la recibió. Una solicitud cruzada conserva una única fila pendiente hasta que la acepte su receptor. Un bloqueo elimina la amistad o solicitud, y al desbloquear la cuenta se puede solicitar una amistad nueva.

`profile_content` usa la audiencia de `posts`, `post_media` y `events`. Un anuncio sale de Actividad al terminar el evento o al cambiar su estado a completado o cancelado. El autor puede abrirlo en Historial y las fotos siguen ligadas al post original. Los objetos de Storage y los detalles se consultan con sus permisos vigentes.
