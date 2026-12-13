begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(9);

select is((select count(*) from careers where level_count = 5), 6::bigint, 'Seis tecnologías de cinco niveles');
select is((select count(*) from careers where level_count = 9), 24::bigint, 'Grado con nueve niveles');
select is((select previous_level_count from careers where code = 'software'), 10::smallint, 'Software conserva la malla anterior');
select ok((select relrowsecurity from pg_class where oid = 'public.career_interests'::regclass), 'RLS activa');
select ok(not has_table_privilege('anon', 'public.career_interests', 'SELECT'), 'Sin acceso anónimo');
select ok(not has_table_privilege('authenticated', 'public.career_interests', 'INSERT, UPDATE, DELETE'), 'El catálogo es de solo lectura');
select ok(not exists (select from careers c left join career_interests ci on ci.career_id = c.id
  group by c.id having count(ci.interest_id) not between 6 and 8), 'Seis a ocho sugerencias por carrera');
select ok(not exists (select from career_interests ci join interests i on i.id = ci.interest_id
  where i.category <> 'academic'), 'Solo sugerencias académicas');
select is((select array_agg(i.slug order by ci.weight desc)
  from careers c join career_interests ci on c.id = ci.career_id join interests i on i.id = ci.interest_id
  where c.code = 'computacion'), array['inteligencia-artificial','programacion','ciencia-de-datos','ciberseguridad','redes','algoritmos'],
  'Computación tiene sus propias prioridades');
select * from finish();
rollback;
