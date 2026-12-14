-- Reemplaza la vista v_produccion_operativa (Supabase la marcaba como SECURITY DEFINER VIEW, crítico)
-- por una función que verifica el permiso del usuario. Aplicada en cmla-dev el 14-dic-2026.
-- En cmla-dev la vista se conservó, sujeta a RLS (security_invoker), para no borrar objetos.
-- En una base nueva la vista ya no se crea en 0001, por eso el bloque condicional.
do $$ begin
  if exists (select 1 from pg_views where schemaname = 'public' and viewname = 'v_produccion_operativa') then
    execute 'alter view v_produccion_operativa set (security_invoker = true)';
    execute 'comment on view v_produccion_operativa is ''Obsoleta: usar public.produccion_operativa(). Sujeta a RLS del usuario.''';
  end if;
end $$;

-- Producción para operación diaria (recepción): sin participación, honorarios ni costos.
-- Función con permisos del propietario, que verifica el permiso del usuario antes de devolver datos.
create or replace function public.produccion_operativa(p_desde date default current_date - 30,
                                                       p_hasta date default current_date)
returns table (production_detail_id uuid, production_record_id uuid, attended_on date,
               professional_id uuid, specialty_id int, patient_id uuid, payer_id int,
               service_id int, quantity numeric, unit_price numeric, discount_amount numeric,
               net_amount numeric, created_by uuid)
language sql stable security definer set search_path = public as $$
  select d.id, r.id, r.attended_on, r.professional_id, r.specialty_id, r.patient_id, r.payer_id,
         d.service_id, d.quantity, d.unit_price, d.discount_amount, d.net_amount, r.created_by
    from production_details d
    join production_records r on r.id = d.production_record_id
   where d.status = 'activo' and r.status = 'activo'
     and r.attended_on between p_desde and p_hasta
     and app.has_permission('produccion.ver')
     and (app.has_permission('cobros.ver_todos') or r.attended_on >= current_date - 30);
$$;
revoke all on function public.produccion_operativa(date, date) from public, anon;
grant execute on function public.produccion_operativa(date, date) to authenticated;
