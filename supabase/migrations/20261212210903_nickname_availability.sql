-- RLS oculta perfiles durante el alta. Comprobar solo la clave, sin revelar la fila.
create function private.nickname_available(nickname_value text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  candidate text := lower(btrim(nickname_value));
begin
  if not private.is_verified() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  return candidate is not null and candidate ~ '^[a-z0-9_]{3,24}$'
    and not exists (select from public.profiles p
                    where p.nickname = candidate and p.id <> auth.uid());
end;
$$;

create function public.nickname_available(nickname_value text) returns boolean
language sql stable security invoker set search_path = ''
return private.nickname_available(nickname_value);

revoke all on function private.nickname_available(text), public.nickname_available(text)
  from public, anon, authenticated;
grant execute on function private.nickname_available(text), public.nickname_available(text)
  to authenticated;
