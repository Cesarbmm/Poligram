-- Conserva las firmas de PostgREST y el rango de profiles_semester_check.
alter table public.profiles
  drop constraint profiles_check2,
  add constraint profiles_completed_identity_check check (
    onboarding_completed_at is null or
    (display_name is not null and nickname is not null and career_id is not null)
  );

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
  if semester_value is not null and semester_value not between 1 and 12 then
    raise exception 'Nivel fuera de rango' using errcode = '23514';
  end if;
  update public.profiles set career_id = career_value, semester = semester_value
    where id = auth.uid();
end;
$$;

revoke execute on function public.save_onboarding_academics(uuid, integer) from public, anon;
grant execute on function public.save_onboarding_academics(uuid, integer) to authenticated;
