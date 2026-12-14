-- =============================================================================
-- 0004 — Gerencia administra el acceso (decisión del Dr. Efraín, 14-dic-2026)
--
-- * Toda persona que se registra queda INACTIVA y sin rol ("pendiente de aprobación").
-- * Gerencia aprueba, asigna o retira roles y desactiva usuarios desde la aplicación.
-- * El primer usuario de Gerencia se asigna manualmente (no hay auto-asignación,
--   para que nadie pueda registrarse primero y quedarse con el control).
-- * Nada se borra: un rol retirado queda con fecha de retiro (revoked_at).
-- =============================================================================

alter table user_roles
  add column revoked_at timestamptz,
  add column revoked_by uuid references users(id);

-- Gerencia puede gestionar usuarios.
insert into role_permissions(role_id, permission_id)
select r.id, p.id from roles r, permissions p
 where r.code = 'gerencia' and p.code = 'usuarios.gestionar'
on conflict do nothing;

-- Solo cuentan los roles vigentes.
create or replace function app.has_permission(p_code text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1
      from user_roles ur
      join users u             on u.id = ur.user_id and u.active
      join role_permissions rp on rp.role_id = ur.role_id
      join permissions p       on p.id = rp.permission_id
     where ur.user_id = auth.uid() and ur.revoked_at is null and p.code = p_code);
$$;

-- Al registrarse en Supabase Auth se crea el perfil, inactivo y sin rol.
create or replace function app.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into users(id, full_name, email, active)
  values (new.id,
          coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'), ''), split_part(new.email, '@', 1)),
          new.email,
          false)
  on conflict (id) do nothing;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function app.handle_new_auth_user();

-- Asignar o retirar un rol. Solo quien tiene 'usuarios.gestionar'.
create or replace function public.admin_set_rol(p_user uuid, p_role text, p_otorgar boolean)
returns void language plpgsql security definer set search_path = public as $$
declare v_role smallint;
begin
  if not app.has_permission('usuarios.gestionar') then
    raise exception 'No tiene permiso para gestionar usuarios';
  end if;
  select id into v_role from roles where code = p_role;
  if v_role is null then raise exception 'Rol inexistente: %', p_role; end if;
  if not p_otorgar and p_user = auth.uid() and p_role = 'gerencia' then
    raise exception 'No puede retirarse a sí mismo el rol de Gerencia';
  end if;

  if p_otorgar then
    insert into user_roles(user_id, role_id, granted_by)
    values (p_user, v_role, auth.uid())
    on conflict (user_id, role_id)
      do update set revoked_at = null, revoked_by = null, granted_by = auth.uid(), granted_at = now();
  else
    update user_roles set revoked_at = now(), revoked_by = auth.uid()
     where user_id = p_user and role_id = v_role and revoked_at is null;
  end if;
end $$;

-- Activar o desactivar un usuario.
create or replace function public.admin_set_activo(p_user uuid, p_activo boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not app.has_permission('usuarios.gestionar') then
    raise exception 'No tiene permiso para gestionar usuarios';
  end if;
  if p_user = auth.uid() and not p_activo then
    raise exception 'No puede desactivar su propia cuenta';
  end if;
  update users set active = p_activo where id = p_user;
end $$;

-- Datos del usuario actual (perfil, roles vigentes y permisos), para el menú de la aplicación.
create or replace function public.mi_perfil()
returns table (id uuid, full_name text, email text, active boolean, roles text[], permisos text[])
language sql stable security definer set search_path = public as $$
  select u.id, u.full_name, u.email, u.active,
         coalesce(array_agg(distinct r.code) filter (where r.code is not null), '{}'),
         coalesce(array_agg(distinct p.code) filter (where p.code is not null and u.active), '{}')
    from users u
    left join user_roles ur       on ur.user_id = u.id and ur.revoked_at is null
    left join roles r             on r.id = ur.role_id
    left join role_permissions rp on rp.role_id = r.id
    left join permissions p       on p.id = rp.permission_id
   where u.id = auth.uid()
   group by u.id;
$$;

-- Lista de usuarios con sus roles vigentes (solo para quien gestiona usuarios).
create or replace function public.admin_listar_usuarios()
returns table (id uuid, full_name text, email text, active boolean, created_at timestamptz, roles text[])
language sql stable security definer set search_path = public as $$
  select u.id, u.full_name, u.email, u.active, u.created_at,
         coalesce(array_agg(r.code order by r.code) filter (where r.code is not null), '{}')
    from users u
    left join user_roles ur on ur.user_id = u.id and ur.revoked_at is null
    left join roles r       on r.id = ur.role_id
   where app.has_permission('usuarios.gestionar')
   group by u.id
   order by u.active, u.created_at desc;
$$;

revoke all on function public.admin_set_rol(uuid, text, boolean)  from public, anon;
revoke all on function public.admin_set_activo(uuid, boolean)      from public, anon;
revoke all on function public.mi_perfil()                          from public, anon;
revoke all on function public.admin_listar_usuarios()              from public, anon;
grant execute on function public.admin_set_rol(uuid, text, boolean) to authenticated;
grant execute on function public.admin_set_activo(uuid, boolean)     to authenticated;
grant execute on function public.mi_perfil()                         to authenticated;
grant execute on function public.admin_listar_usuarios()             to authenticated;
revoke all on function app.handle_new_auth_user() from public, anon, authenticated;
