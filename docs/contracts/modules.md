# Contratos de módulos

## Interfaces de Fase 0

| Contrato | Operaciones | Público |
| --- | --- | --- |
| `AccountRepository` | Registro, login, OTP, recuperación, sesión, identidad, estudios, intereses | Cuenta propia y catálogos tras verificación |
| `FeedRepository` | `rankedFeed(limit)`, `findPost(id)`, `privatePhoto(path)` | Audiencia RLS y URLs firmadas de 60 s |
| `SocialRepository` | `recommendPeople(limit)`, `findPerson(id)` | Miembro activo, filtros de bloqueos y descubrimiento |
| RPC de onboarding | `save_onboarding_identity(name_value, nickname_value)`, `save_onboarding_academics(career_value, semester_value)`, `save_interests(interest_ids, complete_onboarding)` | Usuario verificado, escritura propia |
| Disponibilidad | `nickname_available(nickname_value text) → boolean` | Cuenta activa y verificada. Normaliza espacios y mayúsculas, admite el nombre propio y devuelve falso si el formato es inválido o ya existe otro titular. La escritura sigue sujeta a UNIQUE y puede devolver 23505 |
| RPC transaccionales | `accept_friendship(requester_id)`, `reserve_event(target_id)`, `link_avatar(path_value)` | Solicitud recibida, capacidad y pertenencia, o foto propia |
| Realtime | Inserciones en `public.messages`, filtro `conversation_id=eq.<uuid>` | Participantes autorizados. El canal usa el JWT de la sesión |
| RPC de exploración | `ranked_feed(item_limit)`, `recommend_people(item_limit)` | Intento acotado de lectura con máximo 50 resultados |

`ranked_feed` devuelve ID, autor, texto, fecha UTC, referencias opcionales de evento y fotografía, y puntuación de orden interno. `recommend_people` devuelve ID, nickname, nombre visible, puntuación y razones. La puntuación sirve para ordenar y la interfaz solo muestra las razones.

`save_onboarding_academics(career_value uuid, semester_value integer default null)` requiere una carrera válida. El nivel es `null` al omitirlo o borrarlo, `0` para Nivelación o un entero positivo hasta `careers.level_count`. Una malla anterior documentada admite hasta `previous_level_count`. Al cambiar de carrera se limpia el nivel. El campo `semester` es nullable en los consumidores.

`loadCareers()` lee `career_interests(interest_id, weight)` junto con la unidad y los niveles. Se muestran hasta ocho coincidencias académicas en orden de peso descendente, con desempate por nombre. Todo interés permanece disponible una sola vez. `save_interests` recibe solo la selección explícita, o un conjunto vacío al omitirla.

## M2 · Inicio
`feed_page(section, page_offset, page_size, as_of, target_post)` aplica la audiencia antes del ranking. Devuelve hasta 50 elementos por página con hora de corte del servidor y desempate por fecha e ID. Para ti conserva el 50/30/20 original, Amigos exige amistad aceptada y Guardados ordena por fecha de guardado del usuario. El detalle por UUID conserva la audiencia y permite consultar eventos históricos. Las etiquetas describen intereses, nunca otorgan permisos.

## M3 · Perfil y relaciones

| Operación | Comportamiento |
| --- | --- |
| `profile_by_id(target_id)` | Perfil propio o ajeno visible para un miembro activo. Devuelve nombre, nickname, biografía, carrera, nivel y rutas privadas de avatar y portada. Rechaza el acceso al otro perfil cuando existe un bloqueo en cualquiera de los dos sentidos. |
| `update_my_profile(draft)` | Solo escribe el perfil y la preferencia del titular de la sesión. Acepta nombre visible, nickname, biografía de hasta 300 caracteres, preferencia de descubrimiento y rutas de avatar o portada. Una ruta nula quita la imagen. Un campo omitido conserva su valor. Valida unicidad del nickname y propiedad de cada objeto. |
| `explore_people(query_text, unit_filter, career_filter, page_size, page_offset)` | Búsqueda por prefijo con filtros de unidad y carrera. Una consulta vacía usa las señales y los pesos de `recommend_people` con filtros antes de paginar. Excluye al propio perfil, cuentas inactivas, no descubribles y bloqueos. Las recomendaciones excluyen también amistades y solicitudes pendientes. |
| `change_connection(target_id, action)` | Acciones `request`, `accept`, `reject`, `cancel`, `remove`, `block` y `unblock` sobre el par de cuentas. Solo el receptor acepta o rechaza. Solo el remitente cancela. Bloquear elimina la relación y desbloquear elimina exclusivamente el bloqueo propio. `accept_friendship` conserva su firma original. |
| `connection_state(target_id)` y `my_connections(section, page_offset, page_size)` | Estado de la relación con una persona y listas privadas de solicitudes recibidas, enviadas, amistades y bloqueos propios. |
| `profile_content(target_id, section, page_offset, page_size)` | Aplica RLS a publicaciones, imágenes y eventos. `posts` muestra publicaciones ordinarias, `photos` muestra publicaciones visibles con foto, `activity` muestra eventos programados que aún no han terminado y `history` devuelve eventos concluidos o cancelados al autor del anuncio. |
| `post_comments(target_id, item_limit)` | Conserva los nombres de los autores de comentarios visibles tras desactivar su descubrimiento. Comprueba audiencia y bloqueos antes de devolver los resultados. |

La edición usa `/perfil/editar` y las relaciones se administran en `/amistades`. La ruta `/personas/:id` abre el perfil consultado por UUID.

## Operaciones futuras

- Feed y creación. `publishPost(draft)`, `comment(postId, body)`, `react(postId, kind)`, `savePost(postId)` y `vote(pollId, optionId)`. RLS controla audiencia. La publicación y sus etiquetas y referencias se confirman juntas.
- Comunidades. `listCommunities(kind)`, `joinCommunity(id)`, `changeMemberRole(id, userId, role)`, `listEvents(communityId, from)`, `reserveEvent(id)`, `listMarketplace(communityId)`. El tipo de comunidad declara la capacidad. Los roles son dueño, moderador y miembro.
- Mensajería. `listConversations()`, `subscribeMessages(id)`, `sendMessage(id, draft)`, `requestConversation(userId)`, `markNotificationRead(id)`. Los primeros tipos de mensaje son texto, foto o referencia a una publicación o evento. Los archivos de chat aceptan JPEG, PNG y WebP hasta 5 MiB. Las nuevas mutaciones requieren autorización explícita y pruebas de RLS.
- Moderación. `report(target, reason)`, `resolveReport(id, decision)`. Los estados son `open`, `reviewing`, `resolved` y `dismissed`. Las acciones son registros restringidos.

## Rutas

| Pantalla | Ruta |
| --- | --- |
| Acceso | `/bienvenida`, `/login`, `/registro`, `/verificar`, `/recuperar`, `/recuperar/clave` |
| Onboarding | `/onboarding/identidad`, `/onboarding/estudios`, `/onboarding/intereses`, `/onboarding/listo` |
| Ramas | `/inicio`, `/explorar`, `/crear`, `/comunidad`, `/perfil` |
| Detalles | `/personas/:id`, `/publicaciones/:id`, `/comunidades/:id`, `/eventos/:id`, `/marketplace/:id` |
| Destinos | `/perfil/editar`, `/amistades`, `/marketplace`, `/mensajes`, `/mensajes/:id`, `/notificaciones`, `/preferencias`, `/preferencias/intereses` |
| Debug | `/desarrollo/componentes` |

Un autor conserva el detalle de publicaciones y fotos según audiencia. Los eventos concluidos salen del feed recomendado y se consultarán desde un historial explícito. Sus detalles siguen bajo las reglas de membresía y bloqueo.

Una sesión en recuperación solo puede cambiar de clave o cancelarse. Durante el alta se puede regresar a pasos previos y el servidor determina hasta dónde avanzar. La pantalla de finalización solo se muestra tras guardar el onboarding. Al editar intereses, M1 invalida `recommendationRevision` para renovar `ranked_feed` y `recommend_people` en las ramas que ya están abiertas.

### Crear en M2

publish_post(draft) obtiene el autor de Auth, valida audiencia y pertenencia y guarda texto y etiquetas en una sola transacción. Devuelve el UUID para abrir el detalle. No concede escritura directa en las tablas. Las etiquetas son opcionales.

post_activity consulta totales visibles y estado personal con RLS. interact_post valida el acceso al escribir. Cada cuenta tiene una reacción editable y un guardado privado por publicación. Los comentarios se muestran del más reciente al más antiguo.

El selector Android valida tipo y tamaño antes de la subida a post-media. publish_post exige que el objeto privado sea propio y vincula su ruta, tamaño y tipo desde Storage. Se permite limpiar solo objetos propios pendientes. El lector solicita un enlace de 60 segundos bajo RLS.

`publish_post` admite `listing_id` para vincular un artículo disponible o reservado. `feed_page` vuelve a consultar el resumen de `ListingSummary` sin ampliar la audiencia del artículo. No crea, reserva ni vende artículos; esas operaciones pertenecen a M4.

`publish_post` admite `poll: {question, options, hours}` (pregunta independiente de 1 a 300 caracteres; el formato anterior sin `question` conserva el texto del post como pregunta) (de 2 a 6 opciones distintas; 24, 72 o 168 horas). `post_activity` incluye `poll` para las publicaciones que la tienen. `poll_results(target_id)` devuelve opciones, totales autorizados y voto personal; `vote_post_poll(target_id, option_value)` acepta un único voto por cuenta y comprueba audiencia, opción y cierre en el servidor.

`post_activity` añade `reaction_counts` por tipo y conserva los campos anteriores. `interact_post` acepta `like`, `love`, `funny`, `wow`, `sad`, `angry` y los valores históricos `celebrate`, `support`; el valor vacío retira la reacción. `edit_post(target_id, body_value)` modifica exclusivamente el texto de una publicación propia visible y activa; no cambia la pregunta, votos, audiencia ni adjuntos.

`/crear/evento` abre la creación desde M2. `publish_community_event(community_value, title_value, description_value, location_value, starts_value, ends_value)` exige pertenencia a la comunidad, identidad activa y fechas válidas; crea el evento y su publicación vinculada en una transacción. En comunidades privadas conserva la audiencia comunitaria; en públicas usa la institucional. `event_details(target_id)` devuelve el evento visible bajo RLS, organizador, comunidad, identificador del post, asistentes visibles y confirmación propia. El detalle reutiliza `reserve_event(target_id)`, sin duplicar reservas ni ampliar permisos. `CommunityEventsRepository` es un contrato especializado reutilizable por M4.
