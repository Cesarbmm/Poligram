-- Duración de la malla de cada carrera, sin contar nivelación. Fuentes en references.
alter table public.careers
  add column level_count smallint check (level_count > 0),
  add column previous_level_count smallint check (previous_level_count > level_count);

update public.careers c set level_count = case when u.code = 'ESFOT' then 5 else 9 end
from public.academic_units u where u.id = c.unit_id;
update public.careers set previous_level_count = 10 where code in (
  'agroindustria', 'geologia', 'ingenieria-ambiental', 'mecanica',
  'software', 'tecnologias-de-la-informacion'
);
alter table public.careers alter column level_count set not null;

alter table public.profiles drop constraint profiles_semester_check,
  add constraint profiles_semester_check check (semester >= 0);

-- Las asignaciones antiguas se preservan. Comprobar solo cuando cambie el par.
create function private.validate_academic_level() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and (old.career_id, old.semester) is not distinct from
      (new.career_id, new.semester) then return new; end if;
  if new.semester is not null and not exists (
    select from public.careers c where c.id = new.career_id
      and new.semester between 0 and coalesce(c.previous_level_count, c.level_count)
  ) then
    raise exception 'Nivel fuera del plan de la carrera' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.validate_academic_level() from public, anon, authenticated;
create trigger validate_academic_level before insert or update of career_id, semester
  on public.profiles for each row execute function private.validate_academic_level();

create or replace function public.save_onboarding_academics(
  career_value uuid, semester_value integer default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_verified() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if career_value is null then
    raise exception 'Selecciona una carrera' using errcode = '23514';
  end if;
  update public.profiles set career_id = career_value, semester = semester_value
    where id = auth.uid();
end;
$$;
revoke execute on function public.save_onboarding_academics(uuid, integer) from public, anon;
grant execute on function public.save_onboarding_academics(uuid, integer) to authenticated;

create table public.career_interests (
  career_id uuid not null references public.careers on delete cascade,
  interest_id uuid not null references public.interests on delete cascade,
  weight smallint not null check (weight between 1 and 100),
  primary key (career_id, interest_id)
);
create index career_interests_by_topic on public.career_interests (interest_id);
alter table public.career_interests enable row level security;
revoke all on public.career_interests from public, anon, authenticated;
grant select on public.career_interests to authenticated;
create policy career_interests_verified on public.career_interests
  for select to authenticated using ((select private.is_verified()));

-- Se conserva el ID de quienes eligieron Cocina antes de ampliar la etiqueta.
update public.interests set name = 'Cocina y gastronomía' where slug = 'cocina';

insert into public.interests (slug, name, category)
select slug, label, 'academic' from (values
  ('algoritmos', 'Algoritmos'),
  ('analisis-financiero', 'Análisis financiero'),
  ('aprendizaje-automatico', 'Aprendizaje automático'),
  ('automatizacion', 'Automatización'),
  ('bases-de-datos', 'Bases de datos'),
  ('biotecnologia', 'Biotecnología'),
  ('ciencia-de-datos', 'Ciencia de datos'),
  ('ciberseguridad', 'Ciberseguridad'),
  ('circuitos', 'Circuitos'),
  ('construccion', 'Construcción'),
  ('control-de-calidad', 'Control de calidad'),
  ('desarrollo-movil', 'Desarrollo móvil'),
  ('desarrollo-web', 'Desarrollo web'),
  ('diseno-industrial', 'Diseño industrial'),
  ('diseno-ux', 'Diseño UX'),
  ('econometria', 'Econometría'),
  ('energia', 'Energías renovables'),
  ('estadistica', 'Estadística'),
  ('estructuras', 'Estructuras'),
  ('geofisica', 'Geofísica'),
  ('geotecnia', 'Geotecnia'),
  ('gestion-de-proyectos', 'Gestión de proyectos'),
  ('hidraulica', 'Hidráulica'),
  ('internet-de-las-cosas', 'Internet de las cosas'),
  ('logistica', 'Logística'),
  ('manufactura', 'Manufactura'),
  ('marketing', 'Marketing'),
  ('materiales', 'Materiales'),
  ('modelado-3d', 'Modelado 3D'),
  ('nube', 'Computación en la nube'),
  ('optimizacion', 'Optimización'),
  ('procesos', 'Procesos industriales'),
  ('quimica', 'Química'),
  ('redes', 'Redes'),
  ('saneamiento', 'Saneamiento ambiental'),
  ('simulacion', 'Simulación'),
  ('sistemas-de-informacion', 'Sistemas de información'),
  ('tecnologia-alimentaria', 'Tecnología alimentaria'),
  ('telecomunicaciones', 'Telecomunicaciones'),
  ('tratamiento-de-agua', 'Tratamiento de agua'),
  ('vulcanologia', 'Vulcanología'),
  ('yacimientos', 'Yacimientos')
) as topics(slug, label);

-- El orden inicial asigna pesos editables. Nunca inserta en user_interests.
with affinities(code, slugs) as (values
  ('economia', 'econometria economia estadistica analisis-financiero ciencia-de-datos matematica investigacion'),
  ('fisica', 'fisica simulacion matematica investigacion electronica materiales programacion'),
  ('matematica', 'matematica algoritmos estadistica investigacion optimizacion programacion'),
  ('matematica-aplicada', 'optimizacion simulacion estadistica matematica ciencia-de-datos algoritmos programacion'),
  ('administracion-de-empresas', 'gestion-de-proyectos marketing analisis-financiero economia logistica estadistica'),
  ('ingenieria-de-la-produccion', 'logistica optimizacion procesos control-de-calidad gestion-de-proyectos manufactura automatizacion'),
  ('geologia', 'geofisica vulcanologia geotecnia yacimientos quimica investigacion sostenibilidad'),
  ('petroleos', 'yacimientos geofisica simulacion procesos quimica sostenibilidad'),
  ('ingenieria-ambiental', 'sostenibilidad tratamiento-de-agua saneamiento biotecnologia quimica hidraulica'),
  ('ingenieria-civil', 'estructuras construccion geotecnia hidraulica materiales modelado-3d gestion-de-proyectos'),
  ('electricidad', 'energia circuitos electronica automatizacion fisica simulacion'),
  ('electronica-y-automatizacion', 'electronica automatizacion robotica circuitos internet-de-las-cosas programacion'),
  ('seguridad-de-redes-de-informacion', 'ciberseguridad redes nube programacion algoritmos internet-de-las-cosas'),
  ('tecnologias-de-la-informacion', 'redes nube ciberseguridad bases-de-datos programacion sistemas-de-informacion desarrollo-web'),
  ('telecomunicaciones', 'telecomunicaciones redes electronica internet-de-las-cosas circuitos fisica ciberseguridad'),
  ('materiales', 'materiales manufactura quimica fisica investigacion sostenibilidad control-de-calidad'),
  ('mecanica', 'diseno-industrial manufactura modelado-3d materiales simulacion energia fisica'),
  ('mecatronica', 'robotica automatizacion electronica modelado-3d programacion circuitos inteligencia-artificial'),
  ('agroindustria', 'tecnologia-alimentaria biotecnologia control-de-calidad procesos sostenibilidad quimica'),
  ('ingenieria-quimica', 'quimica procesos biotecnologia simulacion materiales tratamiento-de-agua sostenibilidad'),
  ('ciencia-de-datos-e-inteligencia-artificial', 'ciencia-de-datos aprendizaje-automatico inteligencia-artificial estadistica programacion matematica bases-de-datos'),
  ('computacion', 'inteligencia-artificial programacion ciencia-de-datos ciberseguridad redes algoritmos'),
  ('sistemas-de-informacion', 'sistemas-de-informacion bases-de-datos gestion-de-proyectos ciencia-de-datos programacion nube ciberseguridad'),
  ('software', 'programacion desarrollo-web desarrollo-movil diseno-ux bases-de-datos algoritmos nube'),
  ('tecnologia-superior-en-agua-y-saneamiento-ambiental', 'tratamiento-de-agua saneamiento hidraulica sostenibilidad quimica control-de-calidad'),
  ('tecnologia-superior-en-desarrollo-de-software', 'desarrollo-web desarrollo-movil programacion bases-de-datos diseno-ux nube'),
  ('tecnologia-superior-en-electromecanica', 'circuitos automatizacion electronica manufactura energia robotica'),
  ('tecnologia-superior-en-redes-y-telecomunicaciones', 'redes telecomunicaciones ciberseguridad internet-de-las-cosas nube electronica'),
  ('tecnologia-superior-en-procesamiento-de-alimentos', 'tecnologia-alimentaria control-de-calidad procesos quimica biotecnologia logistica'),
  ('tecnologia-superior-en-procesamiento-industrial-de-la-madera', 'manufactura materiales diseno-industrial procesos sostenibilidad modelado-3d')
)
insert into public.career_interests (career_id, interest_id, weight)
select c.id, i.id, 105 - 5 * t.position
from affinities a
join public.careers c on c.code = a.code
cross join lateral unnest(string_to_array(a.slugs, ' ')) with ordinality t(slug, position)
join public.interests i on i.slug = t.slug;
