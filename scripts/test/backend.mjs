import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, relative } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { cli, root, run } from '../setup/process.mjs';
import { networkFor, stackStatus, start, stop } from '../setup/backend.mjs';
import { checked, fixtureCredentials, fixtureEmail, fixtureId, image, request, seed } from '../seed/seed.mjs';

async function json(status, path, options) {
  return checked(await request(status, path, options), path);
}

async function otp(stack, email, subject, excludedId) {
  const base = 'http://127.0.0.1:' + stack.emailPort + '/api/v1';
  for (let attempt = 0; attempt < 25; attempt++) {
    const inbox = await fetch(base + '/messages', { signal: AbortSignal.timeout(5000) }).then((r) => r.json());
    const message = inbox.messages.find((m) => m.ID !== excludedId && m.Subject.includes(subject) &&
      m.To.some((recipient) => recipient.Address === email));
    if (message) {
      const details = await fetch(base + '/message/' + message.ID, { signal: AbortSignal.timeout(5000) }).then((r) => r.json());
      const code = /<strong>\s*(\d{6})\s*<\/strong>/.exec(details.HTML)?.[1];
      assert.ok(code, 'El correo contiene un OTP de Auth.');
      return { code, id: message.ID };
    }
    await delay(400);
  }
  throw new Error('Mailpit no recibió el OTP de prueba.');
}

function signIn(status, email, password) {
  return json(status, '/auth/v1/token?grant_type=password', { method: 'POST', body: { email, password } });
}

function as(session, body, method = 'POST') {
  return { token: session.access_token, body, method };
}

const rpc = (status, name, session, body = {}) => json(status, '/rest/v1/rpc/' + name, as(session, body));

function realtime(status, session, conversationId) {
  const url = new URL(status.API_URL);
  url.protocol = 'ws:';
  url.pathname = '/realtime/v1/websocket';
  url.searchParams.set('apikey', status.ANON_KEY);
  url.searchParams.set('vsn', '1.0.0');
  const socket = new WebSocket(url);
  const topic = 'realtime:poligram-verification';
  const ids = new Set();
  const events = [];
  let timer;
  const ready = new Promise((resolve, reject) => {
    timer = setTimeout(() => reject(new Error('Realtime no confirmó la suscripción: ' + JSON.stringify(events))), 35000);
    socket.addEventListener('open', () => socket.send(JSON.stringify({
      topic, event: 'phx_join', ref: '1', payload: {
        access_token: session.access_token,
        config: {
          broadcast: { ack: false, self: false }, presence: { key: '' },
          postgres_changes: [{ event: 'INSERT', schema: 'public', table: 'messages',
            filter: 'conversation_id=eq.' + conversationId }],
        },
      },
    })));
    socket.addEventListener('error', () => {
      clearTimeout(timer);
      reject(new Error('No se pudo conectar a Realtime.'));
    });
    socket.addEventListener('message', (event) => {
      const message = JSON.parse(event.data);
      events.push({
        event: message.event,
        status: message.payload?.status,
        extension: message.payload?.extension,
        message: message.event === 'system' ? message.payload?.message : undefined,
        changes: message.payload?.response?.postgres_changes,
      });
      if (message.event === 'phx_reply' && message.ref === '1') {
        if (message.payload.status !== 'ok') {
          clearTimeout(timer);
          reject(new Error('Realtime rechazó el canal.'));
        }
      }
      if (message.event === 'system' && message.payload.extension === 'postgres_changes') {
        if (message.payload.status === 'ok') {
          clearTimeout(timer);
          resolve();
        } else if (message.payload.status === 'error') {
          clearTimeout(timer);
          reject(new Error('Realtime rechazó Postgres Changes: ' + message.payload.message));
        }
      }
      if (message.event === 'postgres_changes') ids.add(message.payload.data.record.id);
    });
  });
  return { ready, ids, events, close() { clearTimeout(timer); socket.close(); } };
}

function counts(stack) {
  return run('docker', ['exec', 'supabase_db_' + stack.id, 'psql', '-U', 'postgres', '-Atc', [
    "select count(*) from auth.users where raw_app_meta_data ? 'poligram_fixture'",
    "select count(*) from public.friendships where status = 'accepted'",
    'select count(*) from public.posts', 'select count(*) from public.communities',
    'select count(*) from public.events', 'select count(*) from public.messages',
    'select count(*) from public.marketplace_listings',
  ].join(';')], { capture: true }).split(/\r?\n/).map(Number);
}

export async function verifyStack(stack) {
  let status = stackStatus(stack);
  const bad = await request(status, '/auth/v1/signup', {
    method: 'POST', body: { email: 'poligram@example.invalid', password: randomBytes(18).toString('base64url') },
  });
  assert.equal(bad.status, 403);
  const password = randomBytes(18).toString('base64url');
  const email = 'poligram-test-' + randomUUID().slice(0, 12) + '@epn.edu.ec';
  const signup = await json(status, '/auth/v1/signup', { method: 'POST', body: { email, password } });
  assert.equal(signup.access_token, undefined);
  const firstLogin = await request(status, '/auth/v1/token?grant_type=password', {
    method: 'POST', body: { email, password },
  });
  assert.equal(firstLogin.ok, false);
  assert.equal((await request(status, '/rest/v1/profiles')).ok, false);

  const firstCode = await otp(stack, email, 'Verifica');
  await delay(15500);
  await json(status, '/auth/v1/resend', { method: 'POST', body: { email, type: 'signup' } });
  const confirmation = await otp(stack, email, 'Verifica', firstCode.id);
  assert.notEqual(confirmation.id, firstCode.id);
  const invalid = String((Number(confirmation.code) + 1) % 1000000).padStart(6, '0');
  assert.equal((await request(status, '/auth/v1/verify', { method: 'POST',
    body: { email, token: invalid, type: 'email' } })).ok, false);
  let newcomer = await json(status, '/auth/v1/verify', { method: 'POST',
    body: { email, token: confirmation.code, type: 'email' } });
  assert.ok(newcomer.access_token);
  assert.deepEqual(await rpc(status, 'ranked_feed', newcomer), []);
  assert.deepEqual(await rpc(status, 'recommend_people', newcomer), []);
  const auth = { token: newcomer.access_token };
  const careers = await json(status, '/rest/v1/careers?select=*,academic_units(name),career_interests(interest_id,weight)&order=code', auth);
  assert.equal(careers.length, 30);
  assert.equal(careers.filter((career) => career.admission_2026_b).length, 28);
  const computing = careers.find((c) => c.code === 'computacion');
  const tech = careers.find((c) => c.code === 'tecnologia-superior-en-desarrollo-de-software');
  const software = careers.find((c) => c.code === 'software');
  const catalog = await json(status, '/rest/v1/interests', auth);
  const suggestionsFor = (career) => career.career_interests.sort((a,b) => b.weight - a.weight)
    .map((link) => catalog.find((i) => i.id === link.interest_id));
  assert.equal(suggestionsFor(computing)[0].slug, 'inteligencia-artificial');
  assert.equal(suggestionsFor(tech)[0].slug, 'desarrollo-web');
  const topics = [suggestionsFor(computing)[0], catalog.find((i) => i.slug === 'musica')];
  const nickname = 'test_' + randomUUID().slice(0, 8);
  const available = (nickname_value) => rpc(status, 'nickname_available', newcomer, { nickname_value });
  assert.equal(await available(' PRUEBA_002 '), false);
  assert.equal(await available('no.valido'), false);
  assert.equal(await available(nickname), true);
  await rpc(status, 'save_onboarding_identity', newcomer, { name_value: 'Cuenta de integración', nickname_value: nickname });
  assert.equal(await available(nickname), true);
  await rpc(status, 'save_onboarding_academics', newcomer, { career_value: careers[0].id, semester_value: 3 });
  for (const [career_value, semester_value] of [[tech.id, 5], [software.id, 10], [computing.id, 9], [computing.id, 0]]) {
    await rpc(status, 'save_onboarding_academics', newcomer, { career_value, semester_value });
    const [current] = await json(status, '/rest/v1/profiles?id=eq.' + newcomer.user.id, auth);
    assert.equal(current.semester, semester_value);
  }
  assert.deepEqual(await json(status, '/rest/v1/user_interests', auth), []);
  for (const [career_value, semester_value] of [[null, 3], [tech.id, 6], [computing.id, -1], [computing.id, 10], [software.id, 11], [careers[0].id, 13]]) {
    const invalidLevel = await request(status, '/rest/v1/rpc/save_onboarding_academics',
      as(newcomer, { career_value, semester_value }));
    assert.equal(invalidLevel.status, 400);
  }
  await rpc(status, 'save_onboarding_academics', newcomer, { career_value: computing.id });
  await rpc(status, 'save_onboarding_academics', newcomer, { career_value: computing.id, semester_value: null });
  await rpc(status, 'save_interests', newcomer, {
    interest_ids: topics.map((topic) => topic.id), complete_onboarding: true,
  });
  newcomer = await signIn(status, email, password);
  const mine = await json(status, '/rest/v1/profiles?id=eq.' + newcomer.user.id, { token: newcomer.access_token });
  assert.equal(mine[0].nickname, nickname);
  assert.equal(mine[0].career_id, computing.id);
  assert.equal(mine[0].semester, null);
  console.log('Alta sin nivel, carrera obligatoria y rango del nivel correctos.');
  assert.ok(mine[0].onboarding_completed_at);
  const persisted = await json(status, '/rest/v1/user_interests', { token: newcomer.access_token });
  assert.deepEqual(persisted.map((row) => row.interest_id).sort(), topics.map((t) => t.id).sort());
  console.log('Registro, OTP, exclusión antes del onboarding y persistencia: correctos.');

  const fixture = fixtureCredentials(stack);
  const [player, friend, outsider, requester] = await Promise.all(
    [2, 3, 6, 30].map((n) => signIn(status, fixtureEmail(n), fixture.password)),
  );
  assert.equal((await request(status, '/rest/v1/rpc/save_onboarding_identity', as(newcomer, {
    name_value: 'Colisión', nickname_value: 'PRUEBA_002',
  }))).status, 409);
  assert.equal((await request(status, '/rest/v1/profiles?id=eq.' + player.user.id,
    as(outsider, { display_name: 'Escritura ajena' }, 'PATCH'))).status, 403);
  const suggestions = await rpc(status, 'recommend_people', player);
  assert.ok(suggestions.length > 0);
  assert.ok(suggestions.every((candidate) => candidate.score >= 0 && candidate.score <= 1 && Array.isArray(candidate.reasons)));
  assert.ok(suggestions.every((candidate) => ![player.user.id, requester.user.id].includes(candidate.id)));
  const feed = await rpc(status, 'ranked_feed', newcomer);
  const firstPage = await rpc(status, 'feed_page', newcomer, { page_size: 5 });
  assert.equal(firstPage.length, 5);
  const secondPage = await rpc(status, 'feed_page', newcomer, { page_size: 5, page_offset: 5, as_of: firstPage[0].as_of });
  assert.deepEqual([...firstPage, ...secondPage].map(p => p.id), feed.slice(0, 10).map(p => p.id));
  assert.deepEqual(await rpc(status, 'feed_page', newcomer, { section: 'friends' }), []);
  assert.deepEqual(await rpc(status, 'feed_page', newcomer, { target_post: fixtureId('post', 31) }), []);
  assert.ok(feed.length > 0);
  assert.ok(feed.every((post) => post.id !== fixtureId('post', 31) && post.score >= 0 && post.score <= 1));
  await rpc(status, 'save_onboarding_academics', newcomer, { career_value: computing.id, semester_value: 0 });
  assert.deepEqual((await rpc(status, 'ranked_feed', newcomer)).map((p) => p.id), feed.map((p) => p.id));
  await rpc(status, 'save_onboarding_academics', newcomer, { career_value: computing.id });
  const initialPeople = await rpc(status, 'recommend_people', newcomer);
  assert.ok(initialPeople.some((p) => p.reasons.includes('Intereses en común')));
  await rpc(status, 'save_interests', newcomer, { interest_ids: [], complete_onboarding: false });
  const withoutTopics = await rpc(status, 'recommend_people', newcomer);
  assert.ok(withoutTopics.length && withoutTopics.every((p) => !p.reasons.includes('Intereses en común')));
  const generic = await rpc(status, 'ranked_feed', newcomer);
  assert.ok(generic.length);
  assert.notDeepEqual(generic.map((p) => p.id), feed.map((p) => p.id));
  await rpc(status, 'save_interests', newcomer, { interest_ids: topics.map((t) => t.id) });
  assert.deepEqual((await rpc(status, 'ranked_feed', newcomer)).map((p) => p.id), feed.map((p) => p.id));

  const avatarPath = player.user.id + '/' + randomUUID() + '.png';
  const invalidImage = await request(status, '/storage/v1/object/avatars/' + player.user.id + '/' + randomUUID() + '.png', {
    ...as(player, Buffer.from('archivo de prueba')), headers: { 'Content-Type': 'application/pdf' },
  });
  assert.equal(invalidImage.ok, false);
  const upload = await request(status, '/storage/v1/object/avatars/' + avatarPath, {
    ...as(player, image), headers: { 'Content-Type': 'image/png' },
  });
  assert.ok(upload.ok, await upload.text());
  await rpc(status, 'link_avatar', player, { path_value: avatarPath });

  const privatePath = '/storage/v1/object/authenticated/post-media/' + fixtureId('post', 31) + '/muestra.png';
  const authorized = await request(status, privatePath, { token: player.access_token });
  assert.ok(authorized.ok);
  assert.deepEqual(Buffer.from(await authorized.arrayBuffer()), image);
  assert.equal((await request(status, privatePath, { token: outsider.access_token })).ok, false);
  const avatarDownload = await request(status, '/storage/v1/object/authenticated/avatars/' + avatarPath,
    { token: player.access_token });
  assert.ok(avatarDownload.ok);
  assert.deepEqual(Buffer.from(await avatarDownload.arrayBuffer()), image);
  console.log('Feed, recomendaciones, unicidad de nickname y Storage privado: correctos.');

  const conversationId = fixtureId('conversation', 1);
  const affected = '/rest/v1/messages?conversation_id=eq.' + conversationId;
  assert.deepEqual(await json(status, affected, { token: outsider.access_token }), []);
  const publish = (draft) => rpc(status, 'publish_post', player, { draft });
  const published = await publish({ body: '  Hola EPN  ', audience: 'institution', tags: [topics[0].id] });
  const [visible] = await rpc(status, 'feed_page', newcomer, { target_post: published });
  assert.equal(visible.body, 'Hola EPN');
  assert.deepEqual(visible.tags, [topics[0].name]);
  const privatePost = await publish({ body: 'Borrador privado', audience: 'self' });
  assert.deepEqual(await rpc(status, 'feed_page', outsider, { target_post: privatePost }), []);
  const denyPublish = async (draft) => assert.equal((await request(status, '/rest/v1/rpc/publish_post', as(player, { draft }))).ok, false);
  await denyPublish({ body: ' ', audience: 'friends' });
  await denyPublish({ body: 'Prueba', audience: 'community', community_id: randomUUID() });

  const interact = (action, value) => rpc(status, 'interact_post', newcomer, {target_id: published, action, value});
  const activity = () => rpc(status, 'post_activity', newcomer, {target_id: published});
  await interact('comment', '  Hola  ');
  await interact('reaction', 'support');
  await interact('reaction', 'like');
  await interact('save', 'true');
  assert.deepEqual(await activity(), {comments: 1, reactions: 1, saved: true, mine: 'like', reaction_counts: {like: 1}});
  assert.equal((await rpc(status, 'post_activity', player, {target_id: published})).saved, false);
  assert.equal((await rpc(status, 'feed_page', newcomer, {section: 'saved'}))[0].id, published);
  await interact('save', 'false');
  await interact('reaction', '');
  assert.deepEqual(await activity(), {comments: 1, reactions: 0, saved: false, mine: null, reaction_counts: {}});
  for (const action of ['comment','reaction','save']) {
    assert.equal((await request(status, '/rest/v1/rpc/interact_post',
      as(outsider, {target_id: privatePost, action, value: action === 'save' ? 'true' : 'like'}))).ok, false);
  }
  const photo = randomUUID() + '/' + player.user.id + '.png';
  const photoUpload = await request(status, '/storage/v1/object/post-media/' + photo, {
    ...as(player, image), headers: { 'Content-Type': 'image/png' },
  });
  assert.ok(photoUpload.ok, await photoUpload.text());
  assert.equal((await request(status, '/rest/v1/rpc/publish_post', as(outsider,
    {draft: { body: 'Otra cuenta', audience: 'institution', photo }}))).ok, false);
  const photoId = await publish({body: 'Foto', audience: 'self', photo});
  assert.equal((await rpc(status, 'feed_page', player, {target_post: photoId}))[0].photo_path, photo);
  const download = '/storage/v1/object/authenticated/post-media/' + photo;
  assert.ok((await request(status, download, {token: player.access_token})).ok);
  assert.equal((await request(status, download, {token: outsider.access_token})).ok, false);

  for (const kind of ['like','love','funny','wow','sad','angry','celebrate','support']) {
    await interact('reaction',kind);
    const state=await rpc(status,'post_activity',newcomer,{target_id:published});
    assert.equal(state.mine,kind);
    assert.deepEqual(state.reaction_counts,{[kind]:1});
    assert.equal(state.reactions,1);
  }
  await interact('reaction','');
  assert.equal((await rpc(status,'post_activity',newcomer,{target_id:published})).mine,null);
  assert.equal((await request(status,'/rest/v1/rpc/interact_post',as(newcomer,{target_id:published,action:'reaction',value:'invalid'}))).ok,false);
  await rpc(status,'edit_post',player,{target_id:published,body_value:'  Texto corregido  '});
  assert.equal((await rpc(status,'feed_page',newcomer,{target_post:published}))[0].body,'Texto corregido');
  assert.equal((await request(status,'/rest/v1/rpc/edit_post',as(newcomer,{target_id:published,body_value:'Ajeno'}))).ok,false);
  assert.equal((await request(status,'/rest/v1/rpc/edit_post',as(player,{target_id:published,body_value:'   '}))).ok,false);

  const pollDraft={body:'Organización del grupo',audience:'institution',poll:{question:'¿Cuándo estudiamos?',hours:24,options:['Lunes','Martes']}};
  const pollPost=await publish(pollDraft);
  const pollFor = (session,id=pollPost)=>rpc(status,'poll_results',session,{target_id:id});
  const poll = await pollFor(newcomer);
  assert.equal(poll.options.length,2);
  assert.equal(poll.question,'¿Cuándo estudiamos?');
  const [first,second]=poll.options;
  const vote=(session,option,id=pollPost)=>rpc(status,'vote_post_poll',session,{target_id:id,option_value:option});
  await vote(newcomer,first.id);
  await vote(newcomer,first.id);
  assert.equal((await pollFor(newcomer)).mine,first.id);
  assert.equal((await pollFor(player)).options[0].votes,1);
  const denyVote=async(session,option,id=pollPost)=>assert.equal((await request(status,'/rest/v1/rpc/vote_post_poll',as(session,{target_id:id,option_value:option}))).ok,false);
  await denyVote(newcomer,second.id);
  await denyVote(player,randomUUID());
  const privatePoll=await publish({...pollDraft,audience:'self'});
  await denyVote(outsider,first.id,privatePoll);
  assert.equal(await pollFor(outsider,privatePoll),null);
  await denyPublish({...pollDraft,poll:{hours:24,options:['Igual','igual']}});
  await denyPublish({...pollDraft,poll:{question:' ',hours:24,options:['A','B']}});
  await rpc(status,'edit_post',player,{target_id:pollPost,body_value:'Descripción corregida'});
  assert.equal((await pollFor(newcomer)).question,poll.question);
  assert.equal((await pollFor(newcomer)).mine,first.id);
  const listings = await json(status, '/rest/v1/marketplace_listings?select=id,title,price_cents&status=eq.available', {token:player.access_token});
  assert.ok(listings.length > 0);
  const listing = listings[0];
  const sharedListing = await publish({body:'Artículo compartido',audience:'institution',listing_id:listing.id});
  const [listingPost] = await rpc(status,'feed_page',player,{target_post:sharedListing});
  assert.equal(listingPost.listing.id,listing.id);
  assert.equal(listingPost.listing.title,listing.title);
  assert.equal(listingPost.listing.price_cents,listing.price_cents);
  const privateListing = await publish({body:'Artículo compartido',audience:'self',listing_id:listing.id});
  assert.deepEqual(await rpc(status,'feed_page',outsider,{target_post:privateListing}),[]);
  assert.deepEqual(await json(status,'/rest/v1/post_listing_refs?post_id=eq.'+privateListing,{token:outsider.access_token}),[]);
  assert.equal((await request(status,'/rest/v1/post_listing_refs',as(player,{post_id:published,listing_id:listing.id}))).ok,false);
  await denyPublish({body:'Artículo compartido',audience:'institution',listing_id:randomUUID()});

  const eventDraft={
    community_value:fixtureId('community',2), title_value:'Taller sintético',
    description_value:'Actividad de prueba', location_value:'Laboratorio de prueba',
    starts_value:new Date(Date.now()+86400000).toISOString(),
    ends_value:new Date(Date.now()+90000000).toISOString(),
  };
  const eventId=await rpc(status,'publish_community_event',player,eventDraft);
  const event=await rpc(status,'event_details',newcomer,{target_id:eventId});
  assert.equal(event.title,eventDraft.title_value);
  assert.equal(event.description,eventDraft.description_value);
  assert.ok(event.post_id);
  const [announcement] = await rpc(status,'feed_page',newcomer,{target_post:event.post_id});
  assert.equal(announcement.event_id,eventId);
  assert.equal(announcement.audience,'institution');
  assert.equal(announcement.event.community_id,eventDraft.community_value);
  const [storedAnnouncement] = await json(status,'/rest/v1/posts?select=community_id,audience&id=eq.'+event.post_id,{token:newcomer.access_token});
  assert.equal(storedAnnouncement.community_id,eventDraft.community_value);
  assert.equal(storedAnnouncement.audience,'institution');
  await rpc(status,'reserve_event',newcomer,{target_id:eventId});
  assert.equal((await rpc(status,'event_details',newcomer,{target_id:eventId})).joined,true);
  const hiddenEvent=await rpc(status,'publish_community_event',player,{...eventDraft,community_value:fixtureId('community',12)});
  const privateEvent = await rpc(status,'event_details',player,{target_id:hiddenEvent});
  assert.equal((await rpc(status,'feed_page',player,{target_post:privateEvent.post_id}))[0].audience,'community');
  assert.equal(await rpc(status,'event_details',outsider,{target_id:hiddenEvent}),null);
  assert.deepEqual(await rpc(status,'feed_page',outsider,{target_post:privateEvent.post_id}),[]);
  assert.equal((await request(status,'/rest/v1/rpc/publish_community_event',as(outsider,{...eventDraft,community_value:fixtureId('community',12)}))).ok,false);
  assert.equal((await request(status,'/rest/v1/rpc/publish_community_event',as(player,{...eventDraft,ends_value:eventDraft.starts_value}))).ok,false);
  assert.equal((await request(status,'/rest/v1/rpc/publish_community_event',as(player,{...eventDraft,title_value:'   '}))).ok,false);

  console.log('M2: publicaciones, reacciones, encuestas, eventos y permisos: correctos.');

  const clients = [player, friend, outsider].map((session) => realtime(status, session, conversationId));
  try {
    await Promise.all(clients.map((client) => client.ready));
    const messageId = randomUUID();
    await rpcMessage(status, player, conversationId, messageId);
    for (let attempt = 0; attempt < 60 && clients.slice(0, 2).some((client) => !client.ids.has(messageId)); attempt++) {
      await delay(400);
    }
    assert.ok(clients[0].ids.has(messageId) && clients[1].ids.has(messageId),
      'Eventos de Realtime: ' + JSON.stringify(clients.map((client) => client.events)));
    await delay(800);
    assert.equal(clients[2].ids.has(messageId), false);
  } finally {
    clients.forEach((client) => client.close());
  }

  await Promise.all([1, 2].map(() => rpc(status, 'accept_friendship', player, { requester_id: requester.user.id })));
  const bookings = await Promise.all([player, friend].map((session) =>
    request(status, '/rest/v1/rpc/reserve_event', as(session, { target_id: fixtureId('event', 9) }))));
  assert.equal(bookings.filter((response) => response.ok).length, 1);
  assert.match(await bookings.find((response) => !response.ok).text(), /No quedan cupos/);
  console.log('RLS de conversaciones, Realtime y operaciones concurrentes: correctos.');

  const m3 = await verifyM3(stack, status, newcomer, outsider, player, careers, { ...event, id: eventId }, published);

  await delay(15000);
  await json(status, '/auth/v1/recover', { method: 'POST', body: { email } });
  const recovery = await otp(stack, email, 'Recupera', confirmation.id);
  const recovered = await json(status, '/auth/v1/verify', { method: 'POST',
    body: { email, token: recovery.code, type: 'recovery' } });
  const newPassword = randomBytes(18).toString('base64url');
  await json(status, '/auth/v1/user', as(recovered, { password: newPassword }, 'PUT'));
  await signIn(status, email, newPassword);
  assert.equal((await request(status, '/auth/v1/token?grant_type=password', {
    method: 'POST', body: { email, password },
  })).ok, false);
  console.log('Recuperación por OTP y cambio de contraseña: correctos.');

  stop(stack);
  start(stack);
  status = stackStatus(stack);
  let healthy = false;
  for (let attempt = 0; attempt < 12 && !healthy; attempt++) {
    try {
      healthy = (await request(status, '/auth/v1/health')).ok;
    } catch (error) {
      if (!(error instanceof TypeError)) throw error;
    }
    if (!healthy) await delay(500);
  }
  assert.ok(healthy, 'Auth no recuperó el servicio después del reinicio.');
  const restored = await signIn(status, email, newPassword);
  const [restoredProfile] = await json(status, '/rest/v1/profiles?id=eq.' + m3.me, { token: restored.access_token });
  assert.equal(restoredProfile.bio, m3.bio);
  assert.equal(restoredProfile.cover_path, m3.coverPath);
  assert.ok((await rpc(status, 'my_connections', restored, { section: 'blocked' })).some((row) => row.id === m3.other));
  const restoredCover = await request(status, '/storage/v1/object/authenticated/covers/' + m3.coverPath,
    { token: restored.access_token });
  assert.ok(restoredCover.ok);
  assert.deepEqual(Buffer.from(await restoredCover.arrayBuffer()), image);
  const persistedPhoto = await request(status, privatePath, { token: (await signIn(status, fixtureEmail(2), fixture.password)).access_token });
  assert.ok(persistedPhoto.ok);
  assert.deepEqual(Buffer.from(await persistedPhoto.arrayBuffer()), image);
  console.log('Persistencia de Auth, PostgreSQL y Storage después de detener y arrancar: correcta.');
}

async function verifyM3(stack, status, newcomer, outsider, player, careers, event, published) {
  const me = newcomer.user.id;
  const other = outsider.user.id;
  const content = (session, target_id, section) => rpc(status, 'profile_content', session, {
    target_id, section, page_size: 50,
  });
  const search = (session, query_text, filters = {}) =>
    rpc(status, 'explore_people', session, { query_text, ...filters });
  const getProfile = (session, id) => json(status, '/rest/v1/profiles?id=eq.' + id, { token: session.access_token });
  const change = (session, target_id, action) => rpc(status, 'change_connection', session, { target_id, action });
  const state = (session, target_id) => rpc(status, 'connection_state', session, { target_id });
  const reject = async (name, session, params) =>
    assert.equal((await request(status, '/rest/v1/rpc/' + name, as(session, params))).ok, false);

  const bio = 'Exploración y proyectos estudiantiles.';
  const nickname = 'm3_' + randomUUID().slice(0, 8);
  const prefix = '@' + nickname.toUpperCase();
  const newProfile = { display_name: 'Perfil para integración', nickname, bio, discoverable: false };
  const coverPath = me + '/' + randomUUID() + '.png';
  const avatarPath = me + '/' + randomUUID() + '.png';
  const gallery = (bucket, path) => '/storage/v1/object/' + bucket + '/' + path;
  const download = (session, bucket, path) =>
    request(status, '/storage/v1/object/authenticated/' + bucket + '/' + path, { token: session.access_token });
  const upload = (session, bucket, path) =>
    request(status, gallery(bucket, path), { ...as(session, image), headers: { 'Content-Type': 'image/png' } });

  assert.equal((await upload(outsider, 'covers', coverPath)).ok, false);
  for (const [bucket, path] of [['covers', coverPath], ['avatars', avatarPath]]) {
    const response = await upload(newcomer, bucket, path);
    assert.ok(response.ok, await response.text());
    assert.equal((await download(outsider, bucket, path)).ok, false);
  }
  await reject('update_my_profile', outsider, { draft: { cover_path: coverPath } });
  await reject('update_my_profile', outsider, { draft: { id: me, bio: 'Cambio ajeno' } });
  await reject('update_my_profile', newcomer, { draft: { bio: 'a'.repeat(301) } });
  await reject('update_my_profile', newcomer, { draft: { nickname: 'prueba_002' } });
  assert.equal((await request(status, '/rest/v1/rpc/update_my_profile', {
    method: 'POST', body: { draft: newProfile },
  })).ok, false);

  await rpc(status, 'update_my_profile', newcomer, {
    draft: { ...newProfile, avatar_path: avatarPath, cover_path: coverPath },
  });
  assert.deepEqual(await getProfile(outsider, me), []);
  const profile = await rpc(status, 'profile_by_id', outsider, { target_id: me });
  assert.equal(profile.bio, bio);
  assert.equal(profile.avatar_path, avatarPath);
  assert.equal(profile.cover_path, coverPath);
  const hiddenComment = 'Comentario visible sin participar en Explorar';
  await rpc(status, 'interact_post', newcomer, { target_id: published, action: 'comment', value: hiddenComment });
  const comments = await rpc(status, 'post_comments', outsider, { target_id: published, item_limit: 100 });
  assert.ok(comments.some((row) => row.body === hiddenComment && row.display_name === newProfile.display_name));
  assert.deepEqual(await search(outsider, prefix), []);
  assert.ok(!(await rpc(status, 'recommend_people', outsider, { item_limit: 50 })).some((row) => row.id === me));
  const privateCover = await download(outsider, 'covers', coverPath);
  assert.ok(privateCover.ok, await privateCover.clone().text());
  assert.deepEqual(Buffer.from(await privateCover.arrayBuffer()), image);
  const clear = await rpc(status, 'update_my_profile', newcomer, { draft: { avatar_path: null, discoverable: true } });
  assert.equal(clear.old_avatar, avatarPath);
  const removed = await request(status, gallery('avatars', avatarPath), as(newcomer, undefined, 'DELETE'));
  assert.ok(removed.ok, await removed.text());
  assert.equal((await download(newcomer, 'avatars', avatarPath)).ok, false);

  assert.deepEqual((await search(outsider, prefix)).map((row) => row.id), [me]);
  assert.deepEqual((await search(outsider, 'Perfil para')).map((row) => row.id), [me]);
  assert.deepEqual(await search(outsider, '%'), []);
  const career = careers.find((item) => item.id === profile.career_id);
  assert.deepEqual((await search(outsider, prefix, { career_filter: career.id })).map((row) => row.id), [me]);
  assert.deepEqual(await search(outsider, prefix, { career_filter: careers.find((item) => item.id !== career.id).id }), []);
  const firstPage = await search(outsider, 'prueba_', { page_size: 3 });
  const nextPage = await search(outsider, 'prueba_', { page_size: 3, page_offset: 3 });
  assert.equal(new Set([...firstPage, ...nextPage].map((row) => row.id)).size, 6);

  const friendsPost = await rpc(status, 'publish_post', newcomer, { draft: {
    body: 'Publicación solo para amistades', audience: 'friends',
  } });
  const seesFriendsPost = async () => (await content(outsider, me, 'posts')).some((entry) => entry.id === friendsPost);
  assert.equal(await seesFriendsPost(), false);
  await change(newcomer, other, 'request');
  assert.equal(await state(newcomer, other), 'outgoing');
  assert.equal(await state(outsider, me), 'incoming');
  await reject('change_connection', newcomer, { target_id: other, action: 'accept' });
  assert.ok((await rpc(status, 'my_connections', outsider, { section: 'incoming' })).some((row) => row.id === me));
  await change(outsider, me, 'reject');
  assert.equal(await state(newcomer, other), 'declined');
  await reject('change_connection', newcomer, { target_id: other, action: 'request' });
  await change(outsider, me, 'request');
  await change(outsider, me, 'cancel');
  assert.equal(await state(outsider, me), 'none');

  await Promise.all([change(newcomer, other, 'request'), change(outsider, me, 'request')]);
  const clientReceived = await state(newcomer, other) === 'incoming';
  const receiver = clientReceived ? newcomer : outsider;
  const sender = clientReceived ? outsider : newcomer;
  await Promise.all([change(receiver, sender.user.id, 'accept'), change(receiver, sender.user.id, 'accept')]);
  assert.equal(await state(outsider, me), 'friends');
  assert.equal(await seesFriendsPost(), true);
  await change(newcomer, other, 'remove');
  assert.equal(await seesFriendsPost(), false);

  await change(outsider, me, 'request');
  await Promise.allSettled([change(newcomer, other, 'accept'), change(newcomer, other, 'block')]);
  assert.deepEqual(await getProfile(outsider, me), []);
  assert.equal(await rpc(status, 'profile_by_id', outsider, { target_id: me }), null);
  assert.deepEqual(await search(outsider, prefix), []);
  assert.equal((await download(outsider, 'covers', coverPath)).ok, false);
  assert.ok((await rpc(status, 'my_connections', newcomer, { section: 'blocked' })).some((row) => row.id === other));
  await reject('change_connection', outsider, { target_id: me, action: 'request' });
  const blockedFeed = await rpc(status, 'feed_page', outsider, { target_post: friendsPost });
  assert.deepEqual(blockedFeed, []);

  // Blocks also apply to institutional publications and issuance of new private URLs.
  await change(newcomer, player.user.id, 'block');
  assert.deepEqual(await content(newcomer, player.user.id, 'posts'), []);
  assert.deepEqual(await rpc(status, 'feed_page', newcomer, { target_post: published }), []);
  await reject('interact_post', newcomer, { target_id: published, action: 'react', value: 'like' });
  assert.equal((await request(status, '/storage/v1/object/sign/covers/' + coverPath,
    as(player, { expiresIn: 60 }))).ok, false);
  await change(newcomer, player.user.id, 'unblock');
  await change(newcomer, other, 'unblock');
  assert.equal(await state(outsider, me), 'none');
  assert.deepEqual((await search(outsider, prefix)).map((row) => row.id), [me]);

  const eventPhoto = event.post_id + '/' + player.user.id + '.png';
  const eventUpload = await upload(player, 'post-media', eventPhoto);
  assert.ok(eventUpload.ok, await eventUpload.text());
  run('docker', ['exec', 'supabase_db_' + stack.id, 'psql', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-c',
    "insert into public.post_media (post_id,object_path,mime_type,bytes) values ('" +
    event.post_id + "','" + eventPhoto + "','image/png'," + image.length + ")"], { capture: true });
  assert.ok((await content(newcomer, player.user.id, 'activity')).some((entry) => entry.event_id === event.id));
  run('docker', ['exec', 'supabase_db_' + stack.id, 'psql', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-c',
    "update public.events set starts_at=now()-interval '2 hours', ends_at=now()-interval '1 hour' where id='" +
    event.id + "'"], { capture: true });
  assert.ok(!(await content(newcomer, player.user.id, 'activity')).some((entry) => entry.event_id === event.id));
  assert.ok((await content(player, player.user.id, 'history')).some((entry) => entry.event_id === event.id));
  assert.deepEqual(await content(newcomer, player.user.id, 'history'), []);
  assert.ok((await content(player, player.user.id, 'photos')).some((entry) => entry.photo_path === eventPhoto));
  assert.ok((await download(player, 'post-media', eventPhoto)).ok);
  await change(newcomer, other, 'block');
  console.log('M3: perfil, privacidad, amistades concurrentes, bloqueos y archivo de actividad: correctos.');
  return { bio, coverPath, me, other };
}

async function rpcMessage(status, session, conversationId, messageId) {
  const response = await request(status, '/rest/v1/messages', as(session, {
    id: messageId, conversation_id: conversationId, sender_id: session.user.id, body: 'Prueba local Realtime',
  }));
  assert.ok(response.ok, await response.text());
}

export async function testBackend() {
  const cwd = mkdtempSync(join(tmpdir(), 'poligram-test-'));
  const stack = { id: 'poligram_test_' + randomBytes(4).toString('hex'), cwd, port: 55321, emailPort: 55324 };
  mkdirSync(join(cwd, 'supabase'));
  for (const directory of ['migrations', 'templates', 'tests']) {
    const source = join(root, 'supabase', directory);
    const destination = join(cwd, 'supabase', directory);
    mkdirSync(destination);
    for (const file of readdirSync(source, { withFileTypes: true })) {
      if (file.isFile()) writeFileSync(join(destination, file.name), readFileSync(join(source, file.name)));
    }
  }
  const config = readFileSync(join(root, 'supabase/config.toml'), 'utf8')
    .replace('project_id = "poligram"', 'project_id = "' + stack.id + '"')
    .replace(/\b5432[0-4]\b/g, (port) => String(Number(port) + 1000));
  writeFileSync(join(cwd, 'supabase/config.toml'), config);
  let started = false;
  let failure;
  try {
    start(stack);
    started = true;
    run(cli, ['test', 'db', '--network-id', networkFor(stack)], { cwd });
    await seed(stack);
    const first = counts(stack);
    assert.deepEqual(first, [120, 300, 200, 12, 30, 500, 24]);
    await seed(stack);
    assert.deepEqual(counts(stack), first);
    await verifyStack(stack);
  } catch (error) {
    failure = error;
    throw error;
  } finally {
    try {
      if (started) {
        stop(stack, { reset: true });
        run('docker', ['network', 'rm', networkFor(stack)], { capture: true });
      }
      if (/^poligram-test-[a-zA-Z0-9]+$/.test(relative(tmpdir(), cwd))) rmSync(cwd, { recursive: true });
    } catch (error) {
      if (!failure) throw error;
      console.error('Limpieza de ' + stack.id + ': ' + error.message);
    }
  }
}
