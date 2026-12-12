# Contratos de módulos

## Interfaces de Fase 0

| Contrato | Operaciones | Público |
| --- | --- | --- |
| `AccountRepository` | Registro, login, OTP, recuperación, sesión, identidad, estudios, intereses | Cuenta propia y catálogos tras verificación |
| `FeedRepository` | `rankedFeed(limit)`, `findPost(id)`, `privatePhoto(path)` | Audiencia RLS y URLs firmadas de 60 s |
| `SocialRepository` | `recommendPeople(limit)`, `findPerson(id)` | Miembro activo, filtros de bloqueos y descubrimiento |
| RPC de onboarding | `save_onboarding_identity(name_value, nickname_value)`, `save_onboarding_academics(career_value, semester_value)`, `save_interests(interest_ids, complete_onboarding)` | Usuario verificado, escritura propia |
| RPC transaccionales | `accept_friendship(requester_id)`, `reserve_event(target_id)`, `link_avatar(path_value)` | Solicitud recibida, capacidad y pertenencia, o foto propia |
| Realtime | Inserciones en `public.messages`, filtro `conversation_id=eq.<uuid>` | Participantes autorizados. El canal usa el JWT de la sesión |
| RPC de exploración | `ranked_feed(item_limit)`, `recommend_people(item_limit)` | Intento acotado de lectura con máximo 50 resultados |

`ranked_feed` devuelve ID, autor, texto, fecha UTC, referencias opcionales de evento y fotografía, y puntuación de orden interno. `recommend_people` devuelve ID, nickname, nombre visible, puntuación y razones. La puntuación sirve para ordenar y la interfaz solo muestra las razones.

## Operaciones futuras

- Feed y creación. `publishPost(draft)`, `comment(postId, body)`, `react(postId, kind)`, `savePost(postId)` y `vote(pollId, optionId)`. RLS controla audiencia. La publicación y sus etiquetas y referencias se confirman juntas.
- Perfil y social. `searchProfiles(nicknamePrefix)`, `requestFriendship(userId)`, `blockUser(userId)`, `updateDiscoveryPreference(enabled)`. El prefijo del nickname usa el índice y la búsqueda excluye cuentas que desactivaron descubrimiento.
- Comunidades. `listCommunities(kind)`, `joinCommunity(id)`, `changeMemberRole(id, userId, role)`, `listEvents(communityId, from)`, `reserveEvent(id)`, `listMarketplace(communityId)`. El tipo de comunidad declara la capacidad. Los roles son dueño, moderador y miembro.
- Mensajería. `listConversations()`, `subscribeMessages(id)`, `sendMessage(id, draft)`, `requestConversation(userId)`, `markNotificationRead(id)`. Los primeros tipos de mensaje son texto, foto o referencia a una publicación o evento. Los archivos de chat aceptan JPEG, PNG y WebP hasta 5 MiB. Las nuevas mutaciones requieren autorización explícita y pruebas de RLS.
- Moderación. `report(target, reason)`, `resolveReport(id, decision)`. Los estados son `open`, `reviewing`, `resolved` y `dismissed`. Las acciones son registros restringidos.

## Rutas

| Pantalla | Ruta |
| --- | --- |
| Acceso | `/bienvenida`, `/login`, `/registro`, `/verificar`, `/recuperar`, `/recuperar/clave` |
| Onboarding | `/onboarding/identidad`, `/onboarding/estudios`, `/onboarding/intereses` |
| Ramas | `/inicio`, `/explorar`, `/crear`, `/comunidad`, `/perfil` |
| Detalles | `/personas/:id`, `/publicaciones/:id`, `/comunidades/:id`, `/eventos/:id`, `/marketplace/:id` |
| Destinos | `/marketplace`, `/mensajes`, `/mensajes/:id`, `/notificaciones`, `/preferencias`, `/preferencias/intereses` |
| Debug | `/desarrollo/componentes` |

Un autor conserva el detalle de publicaciones y fotos según audiencia. Los eventos concluidos salen del feed recomendado y se consultarán desde un historial explícito. Sus detalles siguen bajo las reglas de membresía y bloqueo.
