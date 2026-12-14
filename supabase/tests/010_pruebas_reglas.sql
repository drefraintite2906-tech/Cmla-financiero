-- Pruebas de reglas del esquema (datos FICTICIOS de prueba, solo en base local desechable).
\set ON_ERROR_STOP 1
set client_min_messages = warning;

create or replace function pg_temp.ok(cond boolean, msg text) returns void language plpgsql as $$
begin
  if not cond then raise exception 'FALLÓ: %', msg; end if;
  raise notice 'OK: %', msg;
end $$;

create or replace function pg_temp.must_fail(stmt text, msg text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    raise notice 'OK (rechazado como se esperaba): % -> %', msg, sqlerrm;
    return;
  end;
  raise exception 'FALLÓ: se esperaba rechazo en: %', msg;
end $$;

set client_min_messages = notice;

-- ---------- Usuarios de prueba
insert into auth.users(id, email, raw_user_meta_data) values
 ('00000000-0000-0000-0000-0000000000a1','adm@test.local','{"full_name":"Prueba Administración"}'),
 ('00000000-0000-0000-0000-0000000000a2','rec@test.local','{"full_name":"Prueba Recepción"}'),
 ('00000000-0000-0000-0000-0000000000a3','ger@test.local','{"full_name":"Prueba Gerencia"}');
select pg_temp.ok((select count(*) = 3 and bool_and(not active) from users), 'Usuario nuevo queda inactivo y sin rol (pendiente de aprobación)');
update users set active = true;
insert into user_roles(user_id, role_id)
select '00000000-0000-0000-0000-0000000000a1'::uuid, id from roles where code='administracion' union all
select '00000000-0000-0000-0000-0000000000a2'::uuid, id from roles where code='recepcion' union all
select '00000000-0000-0000-0000-0000000000a3'::uuid, id from roles where code='gerencia';

-- ---------- Catálogo de prueba
insert into services(code, name, specialty_id, income_category_id)
select 'T-LIMP','Servicio odontológico de prueba', s.id, c.id from specialties s, financial_categories c where s.code='ODO' and c.code='I-ODO';
insert into services(code, name, specialty_id, income_category_id)
select 'T-ORTO','Control de ortodoncia de prueba', s.id, c.id from specialties s, financial_categories c where s.code='ORTO' and c.code='I-ORTO';
insert into service_direct_costs(service_id, description, amount, valid_from)
select id, 'Material de prueba', 3.50, current_date - 30 from services where code='T-LIMP';
insert into professionals(id, full_name, primary_specialty_id, professional_type, contract_type, joined_on)
select '00000000-0000-0000-0000-0000000000b1','Profesional Prueba A', id, 'odontologo','servicios_profesionales', current_date - 60 from specialties where code='ODO';
insert into professionals(id, full_name, primary_specialty_id, professional_type, contract_type, joined_on)
select '00000000-0000-0000-0000-0000000000b2','Profesional Prueba B', id, 'ortodoncista','servicios_profesionales', current_date - 60 from specialties where code='ORTO';
insert into financial_accounts(code, name, account_type, opening_date) values ('CAJA','Caja de prueba','caja_efectivo', current_date - 60);
insert into financial_accounts(code, name, account_type, commission_pct, opening_date) values ('TARJ','Tarjeta de prueba','tarjeta', 3, current_date - 60);
-- reglas iniciales retroactivas para la prueba
update professional_participations set valid_from = current_date - 60;

-- ---------- 1. Producción no cobrada y participación odontología 50/50
insert into production_records(id, attended_on, professional_id, specialty_id, payer_id, created_by)
select '00000000-0000-0000-0000-0000000000c1', current_date - 5, '00000000-0000-0000-0000-0000000000b1', s.id, 1,
       '00000000-0000-0000-0000-0000000000a1' from specialties s where code='ODO';
insert into production_details(id, production_record_id, service_id, quantity, unit_price, discount_amount, created_by)
select '00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000c1', id, 1, 45.00, 5.00,
       '00000000-0000-0000-0000-0000000000a1' from services where code='T-LIMP';
select pg_temp.ok((select net_amount = 40 and professional_amount = 20 and clinic_amount = 20 and direct_cost_amount = 3.50
                     from production_details where id='00000000-0000-0000-0000-0000000000d1'),
                  'Odontología: bruto 45 - descuento 5 = neto 40; 50% profesional = 20; clínica = 20; costo directo 3.50');
select pg_temp.ok((select collection_status = 'pendiente' and pending_amount = 40 from v_production_detail_status
                    where production_detail_id='00000000-0000-0000-0000-0000000000d1'),
                  'Producción no cobrada aparece como pendiente, no como dinero recibido');
select pg_temp.ok((select count(*) = 0 from cash_movements), 'Producción no cobrada no genera movimiento de dinero');

-- ---------- 2. Ortodoncia 70/30
insert into production_records(id, attended_on, professional_id, specialty_id, payer_id, created_by)
select '00000000-0000-0000-0000-0000000000c2', current_date - 5, '00000000-0000-0000-0000-0000000000b2', s.id, 1,
       '00000000-0000-0000-0000-0000000000a1' from specialties s where code='ORTO';
insert into production_details(id, production_record_id, service_id, quantity, unit_price, created_by)
select '00000000-0000-0000-0000-0000000000d2','00000000-0000-0000-0000-0000000000c2', id, 1, 33.33,
       '00000000-0000-0000-0000-0000000000a1' from services where code='T-ORTO';
select pg_temp.ok((select professional_amount = 10.00 and clinic_amount = 23.33 from production_details
                    where id='00000000-0000-0000-0000-0000000000d2'),
                  'Ortodoncia 30% de 33.33 = 10.00 (redondeo a centavos); clínica 23.33; suma exacta');

-- ---------- 3. Cambio de porcentaje con vigencia: lo anterior no cambia
update professional_participations set valid_to = current_date - 1
 where specialty_id = (select id from specialties where code='ODO') and valid_to is null;
insert into professional_participations(specialty_id, mode, professional_pct, valid_from, reason)
select id, 'porcentaje', 40, current_date, 'Prueba de cambio de vigencia' from specialties where code='ODO';
select pg_temp.ok((select professional_amount = 20 from production_details where id='00000000-0000-0000-0000-0000000000d1'),
                  'Servicio anterior conserva la participación vigente cuando se realizó (50%)');
insert into production_records(id, attended_on, professional_id, specialty_id, payer_id, created_by)
select '00000000-0000-0000-0000-0000000000c3', current_date, '00000000-0000-0000-0000-0000000000b1', s.id, 1,
       '00000000-0000-0000-0000-0000000000a1' from specialties s where code='ODO';
insert into production_details(id, production_record_id, service_id, quantity, unit_price, created_by)
select '00000000-0000-0000-0000-0000000000d3','00000000-0000-0000-0000-0000000000c3', id, 2, 25.00,
       '00000000-0000-0000-0000-0000000000a1' from services where code='T-LIMP';
select pg_temp.ok((select professional_amount = 20 and clinic_amount = 30 from production_details
                    where id='00000000-0000-0000-0000-0000000000d3'),
                  'Servicio nuevo usa la regla nueva (40% de 50 = 20)');
select pg_temp.must_fail($q$insert into professional_participations(specialty_id, mode, professional_pct, valid_from, reason)
  select id, 'porcentaje', 45, current_date, 'solapada' from specialties where code='ODO'$q$,
  'Dos reglas del mismo alcance no pueden solaparse en fechas');

-- ---------- 4. Regla específica del profesional prevalece sobre la de la especialidad
insert into professional_participations(professional_id, specialty_id, mode, professional_pct, valid_from, reason)
select '00000000-0000-0000-0000-0000000000b1', id, 'porcentaje', 55, current_date, 'Prueba regla individual'
  from specialties where code='ODO';
select pg_temp.ok((select professional_pct = 55 from app.resolve_participation('00000000-0000-0000-0000-0000000000b1',
                   (select id from services where code='T-LIMP'), current_date)),
                  'La regla individual del profesional prevalece sobre la de la especialidad');

-- ---------- 5. Cobro parcial y completo (con comisión de tarjeta)
insert into payments(id, received_on, payer_id, financial_account_id, gross_amount, receipt_number, created_by)
values ('00000000-0000-0000-0000-0000000000e1', current_date, 1, (select id from financial_accounts where code='CAJA'),
        15.00, 'R-0001', '00000000-0000-0000-0000-0000000000a2');
insert into payment_allocations(payment_id, production_detail_id, amount)
values ('00000000-0000-0000-0000-0000000000e1','00000000-0000-0000-0000-0000000000d1', 15.00);
select pg_temp.ok((select collection_status = 'parcial' and collected_amount = 15 and pending_amount = 25
                     from v_production_detail_status where production_detail_id='00000000-0000-0000-0000-0000000000d1'),
                  'Cobro parcial: cobrado 15, pendiente 25');
select pg_temp.ok((select sum(pending_amount) = 25 from accounts_receivable
                    where production_detail_id='00000000-0000-0000-0000-0000000000d1'),
                  'Cuentas por cobrar reflejan el saldo pendiente');
insert into payments(id, received_on, payer_id, financial_account_id, gross_amount, commission_amount, receipt_number,
                     external_reference, created_by)
values ('00000000-0000-0000-0000-0000000000e2', current_date, 1, (select id from financial_accounts where code='TARJ'),
        25.00, 0.75, 'R-0002', 'VOUCHER-123', '00000000-0000-0000-0000-0000000000a2');
select pg_temp.must_fail($q$insert into payment_allocations(payment_id, production_detail_id, amount)
  values ('00000000-0000-0000-0000-0000000000e2','00000000-0000-0000-0000-0000000000d1', 30.00)$q$,
  'Un cobro no puede exceder el saldo pendiente del servicio');
insert into payment_allocations(payment_id, production_detail_id, amount)
values ('00000000-0000-0000-0000-0000000000e2','00000000-0000-0000-0000-0000000000d1', 25.00);
select pg_temp.ok((select collection_status = 'cobrado' and pending_amount = 0 from v_production_detail_status
                    where production_detail_id='00000000-0000-0000-0000-0000000000d1'),
                  'Cobro completo: estado cobrado, pendiente 0');
select pg_temp.ok((select net_amount = 24.25 from payments where id='00000000-0000-0000-0000-0000000000e2'),
                  'Tarjeta: cobro bruto 25.00 - comisión 0.75 = depósito neto 24.25');
select pg_temp.must_fail($q$insert into payments(received_on, payer_id, financial_account_id, gross_amount, receipt_number,
  external_reference) values (current_date, 1, (select id from financial_accounts where code='TARJ'), 25, 'R-0003', 'VOUCHER-123')$q$,
  'No se puede registrar dos veces la misma transacción electrónica');

-- ---------- 6. Libro de movimientos y transferencias
insert into cash_movements(financial_account_id, movement_date, direction, movement_type, amount, payment_id)
values ((select id from financial_accounts where code='CAJA'), current_date, 'entrada', 'cobro', 15.00, '00000000-0000-0000-0000-0000000000e1');
select pg_temp.must_fail($q$insert into cash_movements(financial_account_id, movement_date, direction, movement_type, amount, payment_id)
  values (1, current_date, 'entrada', 'cobro', 15.00, '00000000-0000-0000-0000-0000000000e1')$q$,
  'Un mismo cobro no entra dos veces al libro');
select pg_temp.must_fail($q$update cash_movements set amount = 99$q$, 'El libro de movimientos no se edita');
select pg_temp.must_fail($q$insert into cash_movements(financial_account_id, movement_date, direction, movement_type, amount, description)
  values (1, current_date, 'salida', 'transferencia', 10, 'sin transferencia')$q$,
  'Una transferencia debe estar ligada a su registro de transferencia');
insert into transfers(id, transferred_on, from_account_id, to_account_id, amount)
values ('00000000-0000-0000-0000-0000000000f1', current_date, 1, 2, 10);
insert into cash_movements(financial_account_id, movement_date, direction, movement_type, amount, transfer_id) values
 (1, current_date, 'salida',  'transferencia', 10, '00000000-0000-0000-0000-0000000000f1'),
 (2, current_date, 'entrada', 'transferencia', 10, '00000000-0000-0000-0000-0000000000f1');
select pg_temp.ok((select sum(balance) = 15 from v_account_balances),
                  'Transferencia entre cuentas propias no cambia el total de dinero');

-- ---------- 7. Inmutabilidad y anulación
select pg_temp.must_fail($q$delete from production_details$q$, 'No se borran servicios');
select pg_temp.must_fail($q$update production_details set unit_price = 1 where id='00000000-0000-0000-0000-0000000000d1'$q$,
  'No se editan montos de un servicio registrado');
select pg_temp.must_fail($q$update production_records set status='anulado' where id='00000000-0000-0000-0000-0000000000c2'$q$,
  'Anular exige motivo');
update production_records set status='anulado', void_reason='Prueba de anulación', voided_at=now()
 where id='00000000-0000-0000-0000-0000000000c2';
select pg_temp.ok((select count(*) = 0 from v_production_detail_status where production_detail_id='00000000-0000-0000-0000-0000000000d2'),
                  'Servicio anulado sale de la producción');
select pg_temp.ok((select count(*) >= 2 from audit_logs where table_name='production_records'
                    and record_id='00000000-0000-0000-0000-0000000000c2'),
                  'La anulación queda en auditoría con el estado anterior');

-- ---------- 8. Egresos duplicados y período cerrado
insert into expenses(expense_date, category_id, supplier_name, supplier_tax_id, document_number, description, amount)
select current_date, id, 'Proveedor prueba', '123-45', 'F-001', 'Insumos', 100 from financial_categories where code='E-INSMED';
select pg_temp.must_fail($q$insert into expenses(expense_date, category_id, supplier_name, supplier_tax_id, document_number, description, amount)
  select current_date, id, 'Proveedor prueba', '123-45', 'F-001', 'Insumos', 100 from financial_categories where code='E-INSMED'$q$,
  'No se registra dos veces la misma factura de proveedor');
insert into financial_periods(year, month, starts_on, ends_on, status)
values (2025, 1, '2025-01-01', '2025-01-31', 'cerrado');
select pg_temp.must_fail($q$insert into expenses(expense_date, category_id, supplier_name, description, amount)
  select '2025-01-15', id, 'X', 'en período cerrado', 10 from financial_categories where code='E-AGUA'$q$,
  'No se registra nada en un período cerrado');

-- ---------- 9. Suma individual = total
select pg_temp.ok((select sum(net_amount) from v_production_detail_status)
                  = (select sum(t) from (select professional_id, sum(net_amount) t from v_production_detail_status group by 1) x),
                  'La suma de la producción por profesional coincide con el total');

-- ---------- 10. Permisos (RLS) simulando usuarios autenticados
grant usage on schema public, app, auth to authenticated;
grant select, insert, update on all tables in schema public to authenticated;
grant usage on all sequences in schema public to authenticated;
grant execute on all functions in schema app, auth to authenticated;

set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a2', false); -- recepción
select pg_temp.ok((select count(*) = 0 from expenses), 'Recepción no ve egresos');
select pg_temp.ok((select count(*) = 0 from professional_participations), 'Recepción no ve porcentajes de participación');
select pg_temp.ok((select count(*) = 0 from v_account_balances where balance <> 0) , 'Recepción no ve saldos bancarios');
select pg_temp.must_fail($q$insert into expenses(expense_date, category_id, supplier_name, description, amount)
  select current_date, id, 'X', 'intento', 10 from financial_categories where code='E-AGUA'$q$,
  'Recepción no puede registrar egresos');
insert into production_records(attended_on, professional_id, specialty_id, payer_id, created_by)
select current_date, '00000000-0000-0000-0000-0000000000b1', s.id, 1, '00000000-0000-0000-0000-0000000000a2'
  from specialties s where code='ODO';
select pg_temp.ok(true, 'Recepción sí puede registrar producción');
select pg_temp.ok((select count(*) = 0 from production_details), 'Recepción no ve honorarios ni participación de cada servicio');
select pg_temp.ok((select count(*) > 0 from public.produccion_operativa()), 'Recepción sí ve la producción operativa (sin montos del profesional)');

select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a3', false); -- gerencia
select pg_temp.ok((select count(*) > 0 from expenses), 'Gerencia consulta egresos');
select pg_temp.ok((select count(*) > 0 from production_details), 'Gerencia consulta honorarios y participación');
select pg_temp.must_fail($q$insert into production_records(attended_on, professional_id, specialty_id, payer_id)
  values (current_date, '00000000-0000-0000-0000-0000000000b1', 1, 1)$q$,
  'Gerencia no altera registros operativos');
-- ---------- 11. Gerencia administra el acceso (0004)
reset role;
insert into auth.users(id, email) values ('00000000-0000-0000-0000-0000000000a4','nueva@test.local');
set role authenticated;
select pg_temp.ok((select not active from users where id='00000000-0000-0000-0000-0000000000a4'), 'Nueva recepcionista queda pendiente');
select pg_temp.ok((select count(*) = 4 from public.admin_listar_usuarios()), 'Gerencia ve la lista de usuarios');
select public.admin_set_activo('00000000-0000-0000-0000-0000000000a4', true);
select public.admin_set_rol('00000000-0000-0000-0000-0000000000a4', 'recepcion', true);
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a4', false);
select pg_temp.ok((select 'produccion.registrar' = any(permisos) and roles = '{recepcion}' from public.mi_perfil()),
                  'La recepcionista aprobada por Gerencia ya tiene permisos de recepción');
select pg_temp.must_fail($q$select public.admin_set_rol('00000000-0000-0000-0000-0000000000a4', 'gerencia', true)$q$,
  'Recepción no puede darse más permisos');
select pg_temp.ok((select count(*) = 0 from public.admin_listar_usuarios()), 'Recepción no ve la lista de usuarios');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a3', false);
select pg_temp.must_fail($q$select public.admin_set_rol('00000000-0000-0000-0000-0000000000a3', 'gerencia', false)$q$,
  'Gerencia no puede quitarse su propio rol');
select pg_temp.must_fail($q$select public.admin_set_activo('00000000-0000-0000-0000-0000000000a3', false)$q$,
  'Gerencia no puede desactivarse a sí misma');
select public.admin_set_rol('00000000-0000-0000-0000-0000000000a4', 'recepcion', false);
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a4', false);
select pg_temp.ok((select cardinality(permisos) = 0 from public.mi_perfil()), 'Al retirar el rol, pierde los permisos');
select pg_temp.ok((select count(*) = 0 from public.produccion_operativa()), 'Sin rol no ve producción');
reset role;
select pg_temp.ok((select revoked_at is not null from user_roles ur join roles r on r.id = ur.role_id
                    where ur.user_id='00000000-0000-0000-0000-0000000000a4' and r.code='recepcion'),
                  'El retiro del rol queda registrado (no se borra)');
-- ---------- 12. Profesionales por centro de producción (0005)
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a3', false); -- gerencia
select pg_temp.ok(public.crear_centro('Cardiología', 'medica') is not null, 'Gerencia crea un centro nuevo');
select pg_temp.ok((select code = 'CARD' from specialties where name = 'Cardiología'), 'El código del centro se genera solo');
select pg_temp.must_fail($q$select public.crear_centro('cardiología', 'medica')$q$, 'No se repite el nombre de un centro');
create temp table _p as select public.guardar_profesional(null, 'Dra. Prueba Centros', '8-111-222', null,
  'odontologo', 'servicios_profesionales', current_date,
  (select id from specialties where code='ODO'), array[(select id from specialties where code='ORTO')]) as id;
select pg_temp.ok((select count(*) = 2 from professional_centers where professional_id = (select id from _p) and active),
  'El profesional queda en su centro principal y en el adicional');
select public.guardar_profesional((select id from _p), 'Dra. Prueba Centros', '8-111-222', null,
  'odontologo', 'servicios_profesionales', null, (select id from specialties where code='ODO'), '{}');
select pg_temp.ok((select count(*) = 1 from professional_centers where professional_id = (select id from _p) and active),
  'Al quitar un centro, la asignación se desactiva');
select pg_temp.ok((select count(*) = 2 from professional_centers where professional_id = (select id from _p)),
  'La asignación quitada no se borra');
select public.cambiar_estado_profesional((select id from _p), false);
select pg_temp.ok((select not active and left_on is not null from professionals where id = (select id from _p)),
  'Retirar un profesional lo desactiva con fecha de salida');
select pg_temp.must_fail($q$delete from professional_centers$q$, 'No se pueden borrar asignaciones');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a2', false); -- recepción
select pg_temp.must_fail($q$select public.crear_centro('Neumología', 'medica')$q$, 'Recepción no crea centros');
select pg_temp.must_fail($q$select public.guardar_profesional(null, 'Dr. No Autorizado', null, null, 'otro',
  'planilla', null, 1, '{}')$q$, 'Recepción no registra profesionales');
reset role;
select pg_temp.ok((select count(*) > 0 from audit_logs where table_name = 'professional_centers'),
  'Los cambios de centros quedan en la auditoría');
\echo '==== TODAS LAS PRUEBAS DEL ESQUEMA PASARON ===='
