-- =============================================================================
-- 0005 — Profesionales por centro de producción (pedido del Dr. Efraín, 14-dic-2026)
--
-- * "Centro de producción" = especialidad (tabla specialties): Odontología,
--   Medicina general, Laboratorio, etc. Se pueden crear centros nuevos.
-- * Un profesional puede atender en uno o varios centros; uno es el principal.
-- * Nada se borra: un profesional o una asignación se desactiva y queda en la auditoría.
-- * Mientras la aplicación funciona solo con Gerencia, Gerencia también gestiona
--   profesionales y catálogos (antes era exclusivo de Administración).
-- =============================================================================

insert into role_permissions(role_id, permission_id)
select r.id, p.id from roles r, permissions p
 where r.code = 'gerencia' and p.code in ('honorarios.gestionar', 'catalogos.gestionar')
on conflict do nothing;

-- No dos centros con el mismo nombre (sin importar mayúsculas).
create unique index if not exists specialties_name_unique on specialties (lower(name));

-- Asignación profesional ↔ centro de producción.
create table professional_centers (
  professional_id uuid not null references professionals(id),
  specialty_id    int  not null references specialties(id),
  active          boolean not null default true,
  created_by      uuid references users(id) default auth.uid(),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  primary key (professional_id, specialty_id)
);
create index professional_centers_specialty on professional_centers (specialty_id) where active;

create trigger professional_centers_audit after insert or update or delete on professional_centers
  for each row execute function app.trg_audit();
create trigger professional_centers_no_delete before delete on professional_centers
  for each row execute function app.trg_block_delete();

alter table professional_centers enable row level security;
create policy professional_centers_read on professional_centers for select to authenticated
  using (app.has_permission('honorarios.ver'));
create policy professional_centers_insert on professional_centers for insert to authenticated
  with check (app.has_permission('honorarios.gestionar'));
create policy professional_centers_update on professional_centers for update to authenticated
  using (app.has_permission('honorarios.gestionar'));

-- Los profesionales ya existentes quedan asignados a su centro principal.
insert into professional_centers(professional_id, specialty_id, created_by)
select id, primary_specialty_id, created_by from professionals
on conflict do nothing;

-- -----------------------------------------------------------------------------
-- Crear un centro de producción. Genera el código a partir del nombre.
-- security invoker: las políticas RLS (catalogos.gestionar) deciden.
-- -----------------------------------------------------------------------------
create or replace function public.crear_centro(p_nombre text, p_area specialty_area)
returns int language plpgsql security invoker set search_path = public as $$
declare
  v_nombre text := btrim(regexp_replace(coalesce(p_nombre, ''), '\s+', ' ', 'g'));
  v_base   text;
  v_code   text;
  v_n      int := 1;
  v_id     int;
begin
  if not app.has_permission('catalogos.gestionar') then
    raise exception 'No tiene permiso para crear centros de producción';
  end if;
  if length(v_nombre) < 3 then
    raise exception 'El nombre del centro debe tener al menos 3 letras';
  end if;
  if exists (select 1 from specialties where lower(name) = lower(v_nombre)) then
    raise exception 'Ya existe un centro con ese nombre';
  end if;
  v_base := upper(left(regexp_replace(translate(v_nombre, 'áéíóúüñÁÉÍÓÚÜÑ', 'aeiouunAEIOUUN'), '[^A-Za-z]', '', 'g'), 4));
  if v_base = '' then v_base := 'CEN'; end if;
  v_code := v_base;
  while exists (select 1 from specialties where code = v_code) loop
    v_n := v_n + 1;
    v_code := v_base || v_n;
  end loop;
  insert into specialties(code, name, area) values (v_code, v_nombre, p_area) returning id into v_id;
  return v_id;
end $$;

-- -----------------------------------------------------------------------------
-- Crear o editar un profesional y sus centros en una sola operación.
-- p_id null = nuevo. Los centros que ya no vienen se desactivan (no se borran).
-- -----------------------------------------------------------------------------
create or replace function public.guardar_profesional(
  p_id               uuid,
  p_nombre           text,
  p_cedula           text,
  p_idoneidad        text,
  p_tipo             professional_type,
  p_contrato         contract_type,
  p_ingreso          date,
  p_centro_principal int,
  p_centros          int[])
returns uuid language plpgsql security invoker set search_path = public as $$
declare
  v_id      uuid := p_id;
  v_nombre  text := btrim(regexp_replace(coalesce(p_nombre, ''), '\s+', ' ', 'g'));
  v_centros int[] := array(select distinct unnest(coalesce(p_centros, '{}') || p_centro_principal));
begin
  if not app.has_permission('honorarios.gestionar') then
    raise exception 'No tiene permiso para gestionar profesionales';
  end if;
  if length(v_nombre) < 3 then
    raise exception 'Escriba el nombre completo del profesional';
  end if;
  if p_centro_principal is null then
    raise exception 'Elija el centro de producción principal';
  end if;
  if exists (select 1 from unnest(v_centros) c where not exists
               (select 1 from specialties s where s.id = c and s.active)) then
    raise exception 'Uno de los centros elegidos no existe o está inactivo';
  end if;

  if v_id is null then
    insert into professionals(full_name, id_document, license_number, primary_specialty_id,
                              professional_type, contract_type, joined_on, created_by)
    values (v_nombre, nullif(btrim(p_cedula), ''), nullif(btrim(p_idoneidad), ''), p_centro_principal,
            p_tipo, p_contrato, coalesce(p_ingreso, current_date), auth.uid())
    returning id into v_id;
  else
    update professionals
       set full_name = v_nombre,
           id_document = nullif(btrim(p_cedula), ''),
           license_number = nullif(btrim(p_idoneidad), ''),
           primary_specialty_id = p_centro_principal,
           professional_type = p_tipo,
           contract_type = p_contrato,
           joined_on = coalesce(p_ingreso, joined_on)
     where id = v_id;
    if not found then
      raise exception 'Profesional no encontrado';
    end if;
  end if;

  insert into professional_centers(professional_id, specialty_id)
  select v_id, c from unnest(v_centros) c
  on conflict (professional_id, specialty_id)
    do update set active = true, updated_at = now() where not professional_centers.active;

  update professional_centers
     set active = false, updated_at = now()
   where professional_id = v_id and active and not (specialty_id = any (v_centros));

  return v_id;
end $$;

-- Activar o desactivar (retiro) un profesional. No se borra.
create or replace function public.cambiar_estado_profesional(p_id uuid, p_activo boolean)
returns void language plpgsql security invoker set search_path = public as $$
begin
  if not app.has_permission('honorarios.gestionar') then
    raise exception 'No tiene permiso para gestionar profesionales';
  end if;
  update professionals
     set active = p_activo,
         left_on = case when p_activo then null else greatest(current_date, joined_on) end
   where id = p_id;
  if not found then
    raise exception 'Profesional no encontrado';
  end if;
end $$;

-- Activar o desactivar un centro de producción (sin borrarlo).
create or replace function public.cambiar_estado_centro(p_id int, p_activo boolean)
returns void language plpgsql security invoker set search_path = public as $$
begin
  if not app.has_permission('catalogos.gestionar') then
    raise exception 'No tiene permiso para gestionar centros de producción';
  end if;
  update specialties set active = p_activo where id = p_id;
  if not found then
    raise exception 'Centro no encontrado';
  end if;
end $$;

revoke execute on function public.crear_centro(text, specialty_area) from public, anon;
revoke execute on function public.guardar_profesional(uuid, text, text, text, professional_type, contract_type, date, int, int[]) from public, anon;
revoke execute on function public.cambiar_estado_profesional(uuid, boolean) from public, anon;
revoke execute on function public.cambiar_estado_centro(int, boolean) from public, anon;
grant execute on function public.crear_centro(text, specialty_area) to authenticated;
grant execute on function public.guardar_profesional(uuid, text, text, text, professional_type, contract_type, date, int, int[]) to authenticated;
grant execute on function public.cambiar_estado_profesional(uuid, boolean) to authenticated;
grant execute on function public.cambiar_estado_centro(int, boolean) to authenticated;
grant select, insert, update on professional_centers to authenticated;
