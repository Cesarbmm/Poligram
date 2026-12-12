begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(12);
select is((select count(*)::integer from public.academic_units), 9, 'Nueve unidades académicas');
select is((select count(*)::integer from public.careers), 30, 'Treinta carreras oficiales');
select is((select count(*)::integer from public.careers where admission_2026_b), 28, 'Oferta presencial 2026-B');
select is((select count(*)::integer from public.careers where modality = 'dual'), 2, 'Dos carreras duales');
select is((select count(*)::integer from storage.buckets where not public and file_size_limit = 5242880
  and id in ('avatars','covers','post-media','event-media','marketplace-media','chat-media')),
  6, 'Seis buckets privados con límite de 5 MiB');
select ok(not exists (select from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity), 'RLS en todas las tablas');
select ok(not has_table_privilege('anon', 'public.profiles', 'SELECT'), 'Perfiles fuera del alcance de anon');
select ok(not has_table_privilege('authenticated', 'public.profiles', 'UPDATE'), 'El cliente escribe vía RPC');
select ok(not has_table_privilege('authenticated', 'public.moderation_actions', 'SELECT'), 'Registro de moderación reservado');
select ok(not has_function_privilege('anon', 'public.ranked_feed(integer)', 'EXECUTE'), 'Feed fuera del alcance de anon');
select ok(not has_function_privilege('authenticated', 'public.before_user_created(jsonb)', 'EXECUTE'), 'Hook exclusivo de Auth');
select ok(exists (select from pg_publication_tables where pubname = 'supabase_realtime'
  and schemaname = 'public' and tablename = 'messages'), 'Publicación Realtime acotada a mensajes');
select * from finish();
rollback;
