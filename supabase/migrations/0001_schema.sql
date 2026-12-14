-- =============================================================================
-- CENTRO MÉDICO LOS ANDES — Sistema de Gestión Financiera
-- Esquema de base de datos — FASE 1 (DISEÑO)
--
-- ESTADO: DISEÑADO y VALIDADO en una base PostgreSQL 16 local y desechable.
--         NO se ha ejecutado en Supabase ni en ninguna infraestructura real.
--         Ejecutarlo en Supabase requiere autorización expresa de la gerencia.
--
-- Convenciones:
--   * Montos: NUMERIC(14,2). Porcentajes: NUMERIC(5,2). Cantidades: NUMERIC(10,2).
--   * Nada se borra: los registros se ANULAN (status = 'anulado') con motivo.
--   * Toda tabla operativa tiene created_by / created_at y pasa por auditoría.
--   * Los valores calculados se congelan ("snapshot") al momento del registro.
-- =============================================================================

create extension if not exists btree_gist;
create extension if not exists pgcrypto;

create schema if not exists app;   -- funciones internas (no expuestas por la API)

-- -----------------------------------------------------------------------------
-- 1. TIPOS ENUMERADOS
-- -----------------------------------------------------------------------------
create type record_status        as enum ('activo', 'anulado');
create type professional_type    as enum ('medico_general', 'especialista', 'odontologo', 'ortodoncista',
                                          'psicologo', 'tecnologo', 'otro');
create type contract_type        as enum ('planilla', 'servicios_profesionales', 'alquiler_consultorio', 'mixto');
create type participation_mode   as enum ('porcentaje', 'tarifa_fija', 'por_procedimiento', 'salario', 'especial');
create type settlement_basis     as enum ('produccion', 'cobro');
create type specialty_area       as enum ('medica', 'odontologica', 'diagnostica', 'ocupacional',
                                          'salud_mental', 'otra');
create type category_kind        as enum ('ingreso', 'egreso');
create type expense_class        as enum ('costo_directo', 'honorario', 'gasto_operativo', 'gasto_financiero',
                                          'impuesto', 'inversion', 'financiamiento', 'patrimonial');
create type payer_type           as enum ('particular', 'empresa', 'aseguradora', 'convenio');
create type account_type         as enum ('caja_efectivo', 'yappy', 'banco', 'ach', 'tarjeta');
create type movement_direction   as enum ('entrada', 'salida');
create type movement_type        as enum ('cobro', 'comision', 'otro_ingreso', 'pago_egreso', 'pago_honorario',
                                          'transferencia', 'ajuste_cierre', 'reverso');
create type invoice_status       as enum ('emitida', 'anulada');
create type settlement_status    as enum ('borrador', 'aprobada', 'pagada_parcial', 'pagada', 'anulada');
create type period_status        as enum ('abierto', 'en_cierre', 'cerrado');
create type closing_status       as enum ('abierto', 'cerrado', 'revisado');
create type request_status       as enum ('pendiente', 'aprobada', 'rechazada');

-- -----------------------------------------------------------------------------
-- 2. USUARIOS, ROLES Y PERMISOS
-- -----------------------------------------------------------------------------
create table roles (
  id          smallserial primary key,
  code        text not null unique,               -- recepcion, administracion, gerencia, admin_sistema
  name        text not null
);

create table permissions (
  id          smallserial primary key,
  code        text not null unique,               -- p.ej. 'produccion.registrar'
  description text not null
);

create table role_permissions (
  role_id       smallint not null references roles(id),
  permission_id smallint not null references permissions(id),
  primary key (role_id, permission_id)
);

-- Perfil de aplicación enlazado al usuario de Supabase Auth.
create table users (
  id          uuid primary key references auth.users(id),
  full_name   text not null,
  email       text not null unique,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

create table user_roles (
  user_id     uuid not null references users(id),
  role_id     smallint not null references roles(id),
  granted_by  uuid references users(id),
  granted_at  timestamptz not null default now(),
  primary key (user_id, role_id)
);

-- -----------------------------------------------------------------------------
-- 3. PERÍODOS FINANCIEROS
-- -----------------------------------------------------------------------------
create table financial_periods (
  id          serial primary key,
  year        smallint not null check (year between 2020 and 2100),
  month       smallint not null check (month between 1 and 12),
  starts_on   date not null,
  ends_on     date not null,
  status      period_status not null default 'abierto',
  closed_by   uuid references users(id),
  closed_at   timestamptz,
  unique (year, month),
  check (ends_on >= starts_on)
);

-- -----------------------------------------------------------------------------
-- 4. CATÁLOGOS
-- -----------------------------------------------------------------------------
create table financial_categories (
  id            serial primary key,
  code          text not null unique,
  name          text not null,
  kind          category_kind not null,
  expense_class expense_class,                    -- obligatorio en egresos
  parent_id     int references financial_categories(id),
  in_income_statement boolean not null default true, -- false: inversión, capital de deuda, retiros
  is_system     boolean not null default false,   -- creada por el sistema, no editable
  active        boolean not null default true,
  check ((kind = 'egreso') = (expense_class is not null))
);

create table specialties (
  id          serial primary key,
  code        text not null unique,
  name        text not null,
  area        specialty_area not null,
  active      boolean not null default true
);

create table services (
  id                 serial primary key,
  code               text not null unique,
  name               text not null,
  specialty_id       int not null references specialties(id),
  income_category_id int not null references financial_categories(id),
  requires_professional boolean not null default true,
  active             boolean not null default true
);

-- Tarifas con vigencia: no se sobrescriben, se cierran y se crea una nueva.
create table service_prices (
  id          serial primary key,
  service_id  int not null references services(id),
  payer_type  payer_type not null default 'particular',
  price       numeric(14,2) not null check (price >= 0),
  valid_from  date not null,
  valid_to    date,                                   -- null = vigente
  created_by  uuid references users(id),
  created_at  timestamptz not null default now(),
  check (valid_to is null or valid_to >= valid_from),
  exclude using gist (service_id with =, payer_type with =,
                      daterange(valid_from, valid_to, '[]') with &&)
);

-- Costos directos atribuibles a un servicio (insumos, reactivos, material dental...).
create table service_direct_costs (
  id          serial primary key,
  service_id  int not null references services(id),
  description text not null,
  amount      numeric(14,2) not null check (amount >= 0),
  valid_from  date not null,
  valid_to    date,
  created_by  uuid references users(id),
  created_at  timestamptz not null default now(),
  check (valid_to is null or valid_to >= valid_from)
);

-- -----------------------------------------------------------------------------
-- 5. PROFESIONALES Y PARTICIPACIONES
-- -----------------------------------------------------------------------------
create table professionals (
  id                uuid primary key default gen_random_uuid(),
  full_name         text not null,
  id_document       text unique,                       -- cédula / pasaporte
  license_number    text,                              -- registro / idoneidad
  primary_specialty_id int not null references specialties(id),
  professional_type professional_type not null,
  contract_type     contract_type not null,
  active            boolean not null default true,
  joined_on         date not null,
  left_on           date,
  user_id           uuid references users(id),         -- si el profesional consulta su ficha
  created_by        uuid references users(id),
  created_at        timestamptz not null default now(),
  check (left_on is null or left_on >= joined_on)
);

-- Reglas de participación con fecha de vigencia.
-- Alcance (de más específico a más general):
--   profesional + servicio > profesional + especialidad > profesional > servicio > especialidad
create table professional_participations (
  id                 serial primary key,
  professional_id    uuid references professionals(id),
  specialty_id       int references specialties(id),
  service_id         int references services(id),
  mode               participation_mode not null,
  professional_pct   numeric(5,2) check (professional_pct between 0 and 100),
  clinic_pct         numeric(5,2) generated always as (100 - professional_pct) stored,
  fixed_amount       numeric(14,2) check (fixed_amount >= 0),  -- tarifa fija / por procedimiento
  settlement_basis   settlement_basis not null default 'cobro',
  valid_from         date not null,
  valid_to           date,
  reason             text not null,                    -- motivo del cambio (trazabilidad)
  created_by         uuid references users(id),
  created_at         timestamptz not null default now(),
  check (professional_id is not null or specialty_id is not null or service_id is not null),
  check (valid_to is null or valid_to >= valid_from),
  check (
    (mode = 'porcentaje'                       and professional_pct is not null and fixed_amount is null) or
    (mode in ('tarifa_fija','por_procedimiento') and fixed_amount is not null) or
    (mode = 'salario'                          and coalesce(professional_pct,0) = 0 and fixed_amount is null) or
    (mode = 'especial')
  ),
  -- dos reglas del mismo alcance no pueden solaparse en el tiempo
  exclude using gist (
    (coalesce(professional_id, '00000000-0000-0000-0000-000000000000'::uuid)) with =,
    (coalesce(specialty_id, 0)) with =,
    (coalesce(service_id, 0)) with =,
    daterange(valid_from, valid_to, '[]') with &&)
);

-- -----------------------------------------------------------------------------
-- 6. PAGADORES Y PACIENTES (datos mínimos, sin información clínica)
-- -----------------------------------------------------------------------------
create table payers (
  id          serial primary key,
  payer_type  payer_type not null,
  name        text not null,
  tax_id      text,                                   -- RUC para empresas / aseguradoras
  credit_days smallint not null default 0 check (credit_days >= 0),
  active      boolean not null default true,
  unique (payer_type, name)
);

create table patients (
  id            uuid primary key default gen_random_uuid(),
  record_number text not null unique,                 -- número de expediente
  full_name     text not null,
  id_document   text,
  created_at    timestamptz not null default now()
  -- Sin diagnósticos, antecedentes ni datos clínicos: este sistema es financiero.
);

-- -----------------------------------------------------------------------------
-- 7. PRODUCCIÓN (lo realizado, se haya cobrado o no)
-- -----------------------------------------------------------------------------
create table production_records (                   -- una atención / visita
  id              uuid primary key default gen_random_uuid(),
  attended_on     date not null,
  professional_id uuid not null references professionals(id),
  specialty_id    int not null references specialties(id),
  patient_id      uuid references patients(id),
  payer_id        int not null references payers(id),
  status          record_status not null default 'activo',
  void_reason     text,
  voided_by       uuid references users(id),
  voided_at       timestamptz,
  created_by      uuid references users(id),
  created_at      timestamptz not null default now(),
  check ((status = 'anulado') = (void_reason is not null))
);

create table production_details (                   -- cada servicio realizado en la atención
  id                 uuid primary key default gen_random_uuid(),
  production_record_id uuid not null references production_records(id),
  service_id         int not null references services(id),
  quantity           numeric(10,2) not null check (quantity > 0),
  unit_price         numeric(14,2) not null check (unit_price >= 0),
  discount_amount    numeric(14,2) not null default 0 check (discount_amount >= 0),
  gross_amount       numeric(14,2) generated always as (round(quantity * unit_price, 2)) stored,
  net_amount         numeric(14,2) generated always as (round(quantity * unit_price, 2) - discount_amount) stored,
  -- snapshot de la regla vigente al momento del servicio (no cambia si luego cambia la regla)
  participation_id   int references professional_participations(id),
  participation_mode participation_mode,
  professional_pct   numeric(5,2),
  settlement_basis   settlement_basis,
  professional_amount numeric(14,2),                 -- honorario generado
  clinic_amount      numeric(14,2),                  -- participación de la clínica
  direct_cost_amount numeric(14,2) not null default 0,
  status             record_status not null default 'activo',
  created_by         uuid references users(id),
  created_at         timestamptz not null default now(),
  check (discount_amount <= round(quantity * unit_price, 2)),
  check (professional_amount is null or
         professional_amount + clinic_amount = round(quantity * unit_price, 2) - discount_amount)
);

-- -----------------------------------------------------------------------------
-- 8. FACTURACIÓN (agrupa servicios; el número fiscal viene del sistema de factura electrónica)
-- -----------------------------------------------------------------------------
create table invoices (
  id             uuid primary key default gen_random_uuid(),
  invoice_number text not null unique,               -- correlativo interno
  fiscal_number  text unique,                        -- número de la factura electrónica, si aplica
  payer_id       int not null references payers(id),
  patient_id     uuid references patients(id),
  issued_on      date not null,
  due_on         date not null,
  status         invoice_status not null default 'emitida',
  void_reason    text,
  created_by     uuid references users(id),
  created_at     timestamptz not null default now(),
  check (due_on >= issued_on)
);

create table invoice_lines (
  id                   uuid primary key default gen_random_uuid(),
  invoice_id           uuid not null references invoices(id),
  production_detail_id uuid not null references production_details(id),
  amount               numeric(14,2) not null check (amount > 0),
  active               boolean not null default true  -- false si la factura se anula
);
-- Un servicio solo puede estar en UNA factura vigente.
create unique index ux_invoice_lines_detail_active on invoice_lines(production_detail_id) where active;

-- -----------------------------------------------------------------------------
-- 9. CUENTAS FINANCIERAS, COBROS Y PAGOS
-- -----------------------------------------------------------------------------
create table financial_accounts (
  id               serial primary key,
  code             text not null unique,
  name             text not null,
  account_type     account_type not null,
  bank_name        text,
  commission_pct   numeric(5,2) not null default 0 check (commission_pct between 0 and 100),
  opening_balance  numeric(14,2) not null default 0,
  opening_date     date not null,
  active           boolean not null default true
);

create table cash_sessions (                         -- turnos de caja
  id               uuid primary key default gen_random_uuid(),
  financial_account_id int not null references financial_accounts(id),
  opened_by        uuid not null references users(id),
  opened_at        timestamptz not null default now(),
  opening_amount   numeric(14,2) not null check (opening_amount >= 0),
  closed_by        uuid references users(id),
  closed_at        timestamptz,
  expected_amount  numeric(14,2),
  counted_amount   numeric(14,2),
  difference       numeric(14,2) generated always as (counted_amount - expected_amount) stored,
  notes            text
);
create unique index ux_cash_sessions_one_open on cash_sessions(financial_account_id) where closed_at is null;

create table payments (                              -- dinero recibido
  id                 uuid primary key default gen_random_uuid(),
  received_on        date not null,
  payer_id           int not null references payers(id),
  financial_account_id int not null references financial_accounts(id),
  cash_session_id    uuid references cash_sessions(id),
  gross_amount       numeric(14,2) not null check (gross_amount > 0),
  commission_amount  numeric(14,2) not null default 0 check (commission_amount >= 0),
  net_amount         numeric(14,2) generated always as (gross_amount - commission_amount) stored,
  receipt_number     text not null unique,           -- comprobante
  external_reference text,                           -- nº Yappy / voucher / ACH
  status             record_status not null default 'activo',
  void_reason        text,
  created_by         uuid references users(id),
  created_at         timestamptz not null default now(),
  check (commission_amount <= gross_amount),
  -- evita registrar dos veces la misma transacción electrónica
  unique (financial_account_id, external_reference)
);

-- Aplicación del cobro a servicios concretos (permite cobros parciales y un pago para varios servicios).
create table payment_allocations (
  id                   uuid primary key default gen_random_uuid(),
  payment_id           uuid not null references payments(id),
  production_detail_id uuid not null references production_details(id),
  amount               numeric(14,2) not null check (amount > 0),
  active               boolean not null default true,
  created_at           timestamptz not null default now()
);

-- Otros ingresos que NO provienen de la producción (alquiler de consultorio, intereses, etc.).
create table income_records (
  id                 uuid primary key default gen_random_uuid(),
  recognized_on      date not null,
  category_id        int not null references financial_categories(id),
  description        text not null,
  amount             numeric(14,2) not null check (amount > 0),
  financial_account_id int references financial_accounts(id),  -- null si aún no se cobra
  received_on        date,
  status             record_status not null default 'activo',
  void_reason        text,
  created_by         uuid references users(id),
  created_at         timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 10. EGRESOS
-- -----------------------------------------------------------------------------
create table expenses (                              -- egreso devengado (factura del proveedor)
  id              uuid primary key default gen_random_uuid(),
  expense_date    date not null,                     -- fecha de devengo
  due_on          date,
  category_id     int not null references financial_categories(id),
  supplier_name   text not null,
  supplier_tax_id text,
  document_number text,
  description     text not null,
  amount          numeric(14,2) not null check (amount > 0),
  professional_id uuid references professionals(id), -- costo directo atribuible a un profesional
  service_id      int references services(id),       -- costo directo atribuible a un servicio
  status          record_status not null default 'activo',
  void_reason     text,
  created_by      uuid references users(id),
  created_at      timestamptz not null default now(),
  unique (supplier_tax_id, document_number)          -- evita duplicar la factura del proveedor
);

-- -----------------------------------------------------------------------------
-- 11. HONORARIOS Y LIQUIDACIONES
-- -----------------------------------------------------------------------------
create table professional_settlements (
  id              uuid primary key default gen_random_uuid(),
  professional_id uuid not null references professionals(id),
  period_from     date not null,
  period_to       date not null,
  basis           settlement_basis not null,
  gross_fees      numeric(14,2) not null default 0,
  adjustments     numeric(14,2) not null default 0,  -- +/- con motivo
  adjustment_note text,
  net_payable     numeric(14,2) generated always as (gross_fees + adjustments) stored,
  status          settlement_status not null default 'borrador',
  approved_by     uuid references users(id),
  approved_at     timestamptz,
  created_by      uuid references users(id),
  created_at      timestamptz not null default now(),
  check (period_to >= period_from),
  check (adjustments = 0 or adjustment_note is not null)
);

create table settlement_details (
  id                    uuid primary key default gen_random_uuid(),
  settlement_id         uuid not null references professional_settlements(id),
  production_detail_id  uuid not null references production_details(id),
  payment_allocation_id uuid references payment_allocations(id), -- requerido si basis = 'cobro'
  amount                numeric(14,2) not null check (amount >= 0),
  active                boolean not null default true
);
-- Un mismo servicio (base producción) o un mismo cobro (base cobro) no se liquida dos veces.
create unique index ux_settle_detail_prod on settlement_details(production_detail_id)
  where active and payment_allocation_id is null;
create unique index ux_settle_detail_alloc on settlement_details(payment_allocation_id)
  where active and payment_allocation_id is not null;

-- Salidas de dinero: pagos a proveedores (expenses) o a profesionales (settlements).
create table outgoing_payments (
  id                   uuid primary key default gen_random_uuid(),
  paid_on              date not null,
  financial_account_id int not null references financial_accounts(id),
  expense_id           uuid references expenses(id),
  settlement_id        uuid references professional_settlements(id),
  amount               numeric(14,2) not null check (amount > 0),
  reference            text,
  status               record_status not null default 'activo',
  void_reason          text,
  created_by           uuid references users(id),
  created_at           timestamptz not null default now(),
  check ((expense_id is null) <> (settlement_id is null))   -- exactamente uno
);

-- -----------------------------------------------------------------------------
-- 12. LIBRO DE MOVIMIENTOS FINANCIEROS (solo inserción)
-- -----------------------------------------------------------------------------
create table transfers (                             -- entre cuentas propias: NO es ingreso ni gasto
  id               uuid primary key default gen_random_uuid(),
  transferred_on   date not null,
  from_account_id  int not null references financial_accounts(id),
  to_account_id    int not null references financial_accounts(id),
  amount           numeric(14,2) not null check (amount > 0),
  description      text,
  created_by       uuid references users(id),
  created_at       timestamptz not null default now(),
  check (from_account_id <> to_account_id)
);

create table cash_movements (
  id                   bigserial primary key,
  financial_account_id int not null references financial_accounts(id),
  movement_date        date not null,
  direction            movement_direction not null,
  movement_type        movement_type not null,
  amount               numeric(14,2) not null check (amount > 0),
  payment_id           uuid references payments(id),
  outgoing_payment_id  uuid references outgoing_payments(id),
  income_record_id     uuid references income_records(id),
  transfer_id          uuid references transfers(id),
  cash_session_id      uuid references cash_sessions(id),
  reversal_of          bigint references cash_movements(id),
  description          text,
  created_by           uuid references users(id),
  created_at           timestamptz not null default now(),
  -- cada movimiento tiene un único origen (excepto ajustes de cierre)
  check (num_nonnulls(payment_id, outgoing_payment_id, income_record_id, transfer_id, reversal_of) = 1
         or movement_type = 'ajuste_cierre'),
  check ((movement_type = 'transferencia') = (transfer_id is not null))
);
-- Un reverso por movimiento; un movimiento del mismo tipo por origen
create unique index ux_cm_reversal on cash_movements(reversal_of) where reversal_of is not null;
create unique index ux_cm_payment on cash_movements(payment_id, movement_type) where payment_id is not null and reversal_of is null;
create unique index ux_cm_outgoing on cash_movements(outgoing_payment_id) where outgoing_payment_id is not null and reversal_of is null;
create unique index ux_cm_income on cash_movements(income_record_id) where income_record_id is not null and reversal_of is null;
create unique index ux_cm_transfer on cash_movements(transfer_id, direction) where transfer_id is not null and reversal_of is null;

-- -----------------------------------------------------------------------------
-- 13. CIERRES Y CONCILIACIONES
-- -----------------------------------------------------------------------------
create table daily_closings (
  id                   uuid primary key default gen_random_uuid(),
  closing_date         date not null,
  financial_account_id int not null references financial_accounts(id),
  expected_amount      numeric(14,2) not null,
  counted_amount       numeric(14,2) not null,
  difference           numeric(14,2) generated always as (counted_amount - expected_amount) stored,
  difference_note      text,
  status               closing_status not null default 'cerrado',
  closed_by            uuid references users(id),
  closed_at            timestamptz not null default now(),
  reviewed_by          uuid references users(id),
  unique (closing_date, financial_account_id),
  check (counted_amount = expected_amount or difference_note is not null)
);

create table bank_reconciliations (
  id                   uuid primary key default gen_random_uuid(),
  financial_account_id int not null references financial_accounts(id),
  statement_date       date not null,
  statement_balance    numeric(14,2) not null,
  ledger_balance       numeric(14,2) not null,
  difference           numeric(14,2) generated always as (statement_balance - ledger_balance) stored,
  notes                text,
  reconciled_by        uuid references users(id),
  reconciled_at        timestamptz not null default now(),
  unique (financial_account_id, statement_date)
);

create table monthly_closings (
  id                   serial primary key,
  period_id            int not null unique references financial_periods(id),
  production_total     numeric(14,2) not null,
  recognized_income    numeric(14,2) not null,
  professional_fees    numeric(14,2) not null,
  direct_costs         numeric(14,2) not null,
  operating_expenses   numeric(14,2) not null,
  operating_result     numeric(14,2) not null,
  net_result           numeric(14,2) not null,
  cash_in              numeric(14,2) not null,
  cash_out             numeric(14,2) not null,
  receivables_end      numeric(14,2) not null,
  payables_end         numeric(14,2) not null,
  snapshot             jsonb not null,               -- detalle completo congelado
  closed_by            uuid references users(id),
  closed_at            timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- 14. AUDITORÍA, ADJUNTOS Y SOLICITUDES DE CORRECCIÓN
-- -----------------------------------------------------------------------------
create table audit_logs (
  id          bigserial primary key,
  table_name  text not null,
  record_id   text not null,
  action      text not null check (action in ('INSERT','UPDATE','DELETE')),
  old_data    jsonb,
  new_data    jsonb,
  changed_by  uuid,
  changed_at  timestamptz not null default now()
);

create table attachments (
  id           uuid primary key default gen_random_uuid(),
  entity_table text not null,
  entity_id    text not null,
  storage_path text not null unique,                 -- bucket privado de Supabase Storage
  file_name    text not null,
  mime_type    text not null,
  size_bytes   int not null check (size_bytes > 0 and size_bytes <= 10485760),
  uploaded_by  uuid references users(id),
  uploaded_at  timestamptz not null default now()
);

create table correction_requests (                   -- recepción solicita, administración resuelve
  id            uuid primary key default gen_random_uuid(),
  entity_table  text not null,
  entity_id     text not null,
  reason        text not null,
  status        request_status not null default 'pendiente',
  requested_by  uuid references users(id),
  requested_at  timestamptz not null default now(),
  resolved_by   uuid references users(id),
  resolved_at   timestamptz,
  resolution    text
);

-- -----------------------------------------------------------------------------
-- 15. ÍNDICES
-- -----------------------------------------------------------------------------
create index ix_prod_rec_date       on production_records(attended_on);
create index ix_prod_rec_prof_date  on production_records(professional_id, attended_on);
create index ix_prod_rec_spec_date  on production_records(specialty_id, attended_on);
create index ix_prod_det_record     on production_details(production_record_id);
create index ix_prod_det_service    on production_details(service_id);
create index ix_alloc_payment       on payment_allocations(payment_id);
create index ix_alloc_detail        on payment_allocations(production_detail_id) where active;
create index ix_payments_date       on payments(received_on);
create index ix_expenses_date       on expenses(expense_date);
create index ix_expenses_category   on expenses(category_id);
create index ix_outpay_expense      on outgoing_payments(expense_id);
create index ix_outpay_settlement   on outgoing_payments(settlement_id);
create index ix_cm_account_date     on cash_movements(financial_account_id, movement_date);
create index ix_settle_prof         on professional_settlements(professional_id, period_from);
create index ix_audit_entity        on audit_logs(table_name, record_id);
create index ix_participation_lookup on professional_participations(professional_id, service_id, specialty_id, valid_from);

-- -----------------------------------------------------------------------------
-- 16. FUNCIONES DE NEGOCIO
-- -----------------------------------------------------------------------------

-- ¿El usuario actual tiene el permiso?
create or replace function app.has_permission(p_code text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1
      from user_roles ur
      join users u            on u.id = ur.user_id and u.active
      join role_permissions rp on rp.role_id = ur.role_id
      join permissions p       on p.id = rp.permission_id
     where ur.user_id = auth.uid() and p.code = p_code);
$$;

-- Regla de participación vigente para (profesional, servicio, fecha). La más específica gana.
create or replace function app.resolve_participation(p_professional uuid, p_service int, p_date date)
returns professional_participations language sql stable set search_path = public as $$
  select pp.*
    from professional_participations pp
    join services s on s.id = p_service
   where p_date >= pp.valid_from and (pp.valid_to is null or p_date <= pp.valid_to)
     and (pp.professional_id is null or pp.professional_id = p_professional)
     and (pp.service_id      is null or pp.service_id      = p_service)
     and (pp.specialty_id    is null or pp.specialty_id    = s.specialty_id)
   order by (pp.professional_id is not null and pp.service_id   is not null) desc,
            (pp.professional_id is not null and pp.specialty_id is not null) desc,
            (pp.professional_id is not null) desc,
            (pp.service_id is not null) desc,
            (pp.specialty_id is not null) desc
   limit 1;
$$;

-- Calcula y congela participación y costo directo al registrar un servicio.
create or replace function app.trg_production_detail_snapshot()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_rec  production_records;
  v_rule professional_participations;
  v_net  numeric(14,2);
  v_prof numeric(14,2);
  v_cost numeric(14,2);
begin
  select * into v_rec from production_records where id = new.production_record_id;
  v_rule := app.resolve_participation(v_rec.professional_id, new.service_id, v_rec.attended_on);
  if v_rule.id is null then
    raise exception 'No existe regla de participación vigente para el profesional % y el servicio % al %',
      v_rec.professional_id, new.service_id, v_rec.attended_on;
  end if;

  v_net := round(new.quantity * new.unit_price, 2) - new.discount_amount;
  v_prof := case v_rule.mode
              when 'porcentaje'        then round(v_net * v_rule.professional_pct / 100, 2)
              when 'tarifa_fija'       then least(v_rule.fixed_amount, v_net)
              when 'por_procedimiento' then least(round(v_rule.fixed_amount * new.quantity, 2), v_net)
              when 'salario'           then 0
              else coalesce(new.professional_amount, 0)    -- 'especial': monto indicado por administración
            end;

  select coalesce(sum(round(c.amount * new.quantity, 2)), 0) into v_cost
    from service_direct_costs c
   where c.service_id = new.service_id
     and v_rec.attended_on >= c.valid_from and (c.valid_to is null or v_rec.attended_on <= c.valid_to);

  new.participation_id    := v_rule.id;
  new.participation_mode  := v_rule.mode;
  new.professional_pct    := v_rule.professional_pct;
  new.settlement_basis    := v_rule.settlement_basis;
  new.professional_amount := v_prof;
  new.clinic_amount       := v_net - v_prof;            -- por diferencia: la suma siempre cuadra
  new.direct_cost_amount  := v_cost;
  return new;
end $$;

create trigger production_detail_snapshot
  before insert on production_details
  for each row execute function app.trg_production_detail_snapshot();

-- Un cobro no puede aplicarse por más de lo pendiente del servicio ni por más del pago.
create or replace function app.trg_payment_allocation_check()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_net numeric(14,2); v_applied numeric(14,2); v_pay numeric(14,2); v_pay_used numeric(14,2);
begin
  select net_amount into v_net from production_details where id = new.production_detail_id and status = 'activo';
  if v_net is null then raise exception 'Servicio inexistente o anulado'; end if;
  select coalesce(sum(amount),0) into v_applied from payment_allocations
   where production_detail_id = new.production_detail_id and active and id <> new.id;
  if v_applied + new.amount > v_net then
    raise exception 'El cobro (%) excede el saldo pendiente del servicio (%)', new.amount, v_net - v_applied;
  end if;
  select gross_amount into v_pay from payments where id = new.payment_id and status = 'activo';
  if v_pay is null then raise exception 'Pago inexistente o anulado'; end if;
  select coalesce(sum(amount),0) into v_pay_used from payment_allocations
   where payment_id = new.payment_id and active and id <> new.id;
  if v_pay_used + new.amount > v_pay then
    raise exception 'La aplicación excede el monto del pago';
  end if;
  return new;
end $$;

create trigger payment_allocation_check
  before insert or update on payment_allocations
  for each row execute function app.trg_payment_allocation_check();

-- No se borra nada: los registros se anulan.
create or replace function app.trg_block_delete()
returns trigger language plpgsql as $$
begin
  raise exception 'No se permite borrar registros de %. Use la anulación con motivo.', tg_table_name;
end $$;

-- El libro de movimientos y la auditoría son de solo inserción.
create or replace function app.trg_append_only()
returns trigger language plpgsql as $$
begin
  raise exception 'La tabla % es de solo inserción. Corrija con un movimiento de reverso.', tg_table_name;
end $$;

-- Los campos económicos de un servicio registrado no se editan: se anula y se registra de nuevo.
create or replace function app.trg_production_detail_immutable()
returns trigger language plpgsql as $$
begin
  if (new.quantity, new.unit_price, new.discount_amount, new.service_id, new.production_record_id,
      new.professional_amount, new.clinic_amount)
     is distinct from
     (old.quantity, old.unit_price, old.discount_amount, old.service_id, old.production_record_id,
      old.professional_amount, old.clinic_amount) then
    raise exception 'Los montos de un servicio registrado no se modifican. Anúlelo y regístrelo de nuevo.';
  end if;
  return new;
end $$;

create trigger production_detail_immutable
  before update on production_details
  for each row execute function app.trg_production_detail_immutable();

-- Período cerrado: no se registra ni se modifica nada con fecha dentro de él.
create or replace function app.assert_period_open(p_date date)
returns void language plpgsql stable set search_path = public as $$
begin
  if exists (select 1 from financial_periods
              where p_date between starts_on and ends_on and status = 'cerrado') then
    raise exception 'El período de % está cerrado. Registre el ajuste en el período abierto.', p_date;
  end if;
end $$;

-- El nombre de la columna de fecha llega como argumento del trigger.
create or replace function app.trg_period_guard()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform app.assert_period_open((to_jsonb(new) ->> tg_argv[0])::date);
  if tg_op = 'UPDATE' then
    perform app.assert_period_open((to_jsonb(old) ->> tg_argv[0])::date);
  end if;
  return new;
end $$;

-- Auditoría genérica.
create or replace function app.trg_audit()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into audit_logs(table_name, record_id, action, old_data, new_data, changed_by)
  values (tg_table_name,
          coalesce(to_jsonb(coalesce(new, old))->>'id', md5(to_jsonb(coalesce(new, old))::text)),
          tg_op,
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end,
          auth.uid());
  return coalesce(new, old);
end $$;

-- Aplicación de triggers
do $$
declare
  t text;
  guarded text[][] := array[
      ['production_records','attended_on'], ['payments','received_on'], ['expenses','expense_date'],
      ['outgoing_payments','paid_on'], ['income_records','recognized_on'],
      ['cash_movements','movement_date'], ['transfers','transferred_on']];
begin
  -- auditoría + prohibición de borrado en todas las tablas operativas y de configuración
  foreach t in array array[
    'roles','permissions','role_permissions','users','user_roles','financial_periods',
    'financial_categories','specialties','services','service_prices','service_direct_costs',
    'professionals','professional_participations','payers','patients',
    'production_records','production_details','invoices','invoice_lines',
    'financial_accounts','cash_sessions','payments','payment_allocations','income_records',
    'expenses','professional_settlements','settlement_details','outgoing_payments',
    'transfers','cash_movements','daily_closings','bank_reconciliations','monthly_closings',
    'attachments','correction_requests']
  loop
    execute format('create trigger %I_audit after insert or update or delete on %I
                    for each row execute function app.trg_audit()', t, t);
    execute format('create trigger %I_no_delete before delete on %I
                    for each row execute function app.trg_block_delete()', t, t);
  end loop;

  -- control de período cerrado
  for i in 1 .. array_length(guarded, 1) loop
    execute format('create trigger %I_period_guard before insert or update on %I
                    for each row execute function app.trg_period_guard(%L)',
                   guarded[i][1], guarded[i][1], guarded[i][2]);
  end loop;
end $$;

create trigger cash_movements_append_only before update on cash_movements
  for each row execute function app.trg_append_only();
create trigger audit_logs_append_only before update or delete on audit_logs
  for each row execute function app.trg_append_only();

-- -----------------------------------------------------------------------------
-- 17. VISTAS DE NEGOCIO (calculadas, no se duplican datos)
-- -----------------------------------------------------------------------------

-- Estado de cada servicio: facturado, cobrado, pendiente.
create view v_production_detail_status with (security_invoker = true) as
select d.id                      as production_detail_id,
       r.attended_on, r.professional_id, r.specialty_id, r.payer_id, r.patient_id,
       d.service_id, d.quantity, d.gross_amount, d.discount_amount, d.net_amount,
       d.professional_amount, d.clinic_amount, d.direct_cost_amount, d.settlement_basis,
       exists (select 1 from invoice_lines il where il.production_detail_id = d.id and il.active) as invoiced,
       coalesce(a.collected, 0)              as collected_amount,
       d.net_amount - coalesce(a.collected, 0) as pending_amount,
       case when coalesce(a.collected,0) = 0            then 'pendiente'
            when coalesce(a.collected,0) < d.net_amount then 'parcial'
            else 'cobrado' end              as collection_status
  from production_details d
  join production_records r on r.id = d.production_record_id
  left join (select production_detail_id, sum(amount) collected
               from payment_allocations where active group by 1) a
         on a.production_detail_id = d.id
 where d.status = 'activo' and r.status = 'activo';

-- Cuentas por cobrar (derivadas; no se guardan dos veces).
create view accounts_receivable with (security_invoker = true) as
select s.payer_id, p.name as payer_name, p.payer_type,
       s.production_detail_id, s.attended_on,
       s.attended_on + p.credit_days as due_on,
       s.net_amount, s.collected_amount, s.pending_amount,
       greatest(current_date - (s.attended_on + p.credit_days), 0) as days_overdue
  from v_production_detail_status s
  join payers p on p.id = s.payer_id
 where s.pending_amount > 0;

-- Cuentas por pagar: proveedores + honorarios aprobados no pagados.
create view accounts_payable with (security_invoker = true) as
select 'proveedor'::text as payable_type, e.id as source_id, e.supplier_name as creditor,
       e.expense_date as accrued_on, e.due_on, e.amount,
       coalesce(op.paid, 0) as paid, e.amount - coalesce(op.paid, 0) as balance
  from expenses e
  left join (select expense_id, sum(amount) paid from outgoing_payments
              where status = 'activo' and expense_id is not null group by 1) op on op.expense_id = e.id
 where e.status = 'activo' and e.amount - coalesce(op.paid, 0) > 0
union all
select 'honorario', s.id, pr.full_name, s.period_to, s.period_to, s.net_payable,
       coalesce(op.paid, 0), s.net_payable - coalesce(op.paid, 0)
  from professional_settlements s
  join professionals pr on pr.id = s.professional_id
  left join (select settlement_id, sum(amount) paid from outgoing_payments
              where status = 'activo' and settlement_id is not null group by 1) op on op.settlement_id = s.id
 where s.status in ('aprobada','pagada_parcial') and s.net_payable - coalesce(op.paid, 0) > 0;

-- Producción para operación diaria (recepción): sin participación, honorarios ni costos.
-- Vista con permisos del propietario (no security_invoker) y filtro explícito de permiso.
create view v_produccion_operativa as
select d.id as production_detail_id, r.id as production_record_id, r.attended_on, r.professional_id,
       r.specialty_id, r.patient_id, r.payer_id, d.service_id, d.quantity, d.unit_price,
       d.discount_amount, d.net_amount, r.created_by
  from production_details d
  join production_records r on r.id = d.production_record_id
 where d.status = 'activo' and r.status = 'activo'
   and app.has_permission('produccion.ver')
   and (app.has_permission('cobros.ver_todos') or r.attended_on >= current_date - 30);

-- Saldo de cada cuenta según el libro.
create view v_account_balances with (security_invoker = true) as
select fa.id as financial_account_id, fa.name, fa.account_type,
       fa.opening_balance
       + coalesce(sum(case when cm.direction = 'entrada' then cm.amount else -cm.amount end), 0) as balance
  from financial_accounts fa
  left join cash_movements cm on cm.financial_account_id = fa.id
 group by fa.id;

-- -----------------------------------------------------------------------------
-- 18. SEGURIDAD A NIVEL DE FILA (RLS)
-- -----------------------------------------------------------------------------
-- Regla general: RLS activado en todas las tablas. Sin política = sin acceso.
-- Las escrituras sensibles (cierres, liquidaciones, anulaciones) se hacen mediante
-- funciones del servidor que validan permisos; la app nunca usa la service key en el navegador.

do $$
declare t text;
begin
  foreach t in array array[
    'roles','permissions','role_permissions','users','user_roles','financial_periods',
    'financial_categories','specialties','services','service_prices','service_direct_costs',
    'professionals','professional_participations','payers','patients',
    'production_records','production_details','invoices','invoice_lines',
    'financial_accounts','cash_sessions','payments','payment_allocations','income_records',
    'expenses','professional_settlements','settlement_details','outgoing_payments',
    'transfers','cash_movements','daily_closings','bank_reconciliations','monthly_closings',
    'audit_logs','attachments','correction_requests']
  loop
    execute format('alter table %I enable row level security', t);
  end loop;
end $$;

-- Catálogos: lectura para todo usuario activo; escritura según permiso.
do $$
declare t text;
begin
  foreach t in array array['financial_categories','specialties','services','service_prices','payers','financial_accounts']
  loop
    execute format('create policy %I_read on %I for select to authenticated
                    using (exists (select 1 from users u where u.id = auth.uid() and u.active))', t, t);
    execute format('create policy %I_write on %I for insert to authenticated
                    with check (app.has_permission(''catalogos.gestionar''))', t, t);
    execute format('create policy %I_update on %I for update to authenticated
                    using (app.has_permission(''catalogos.gestionar''))', t, t);
  end loop;
end $$;

-- Producción: recepción y administración registran; todos los roles con permiso leen.
create policy production_records_read on production_records for select to authenticated
  using (app.has_permission('produccion.ver'));
create policy production_records_insert on production_records for insert to authenticated
  with check (app.has_permission('produccion.registrar') and created_by = auth.uid());
create policy production_records_void on production_records for update to authenticated
  using (app.has_permission('produccion.anular'));

-- El detalle con honorarios y participaciones solo lo ve quien tiene acceso a honorarios.
-- Recepción consulta la producción por la vista v_produccion_operativa (sin montos del profesional).
create policy production_details_read on production_details for select to authenticated
  using (app.has_permission('honorarios.ver'));
create policy production_details_insert on production_details for insert to authenticated
  with check (app.has_permission('produccion.registrar') and created_by = auth.uid());
create policy production_details_void on production_details for update to authenticated
  using (app.has_permission('produccion.anular'));

-- Cobros.
create policy payments_read on payments for select to authenticated
  using (app.has_permission('cobros.ver_todos')
         or (app.has_permission('cobros.registrar') and created_by = auth.uid()
             and received_on = current_date));
create policy payments_insert on payments for insert to authenticated
  with check (app.has_permission('cobros.registrar') and created_by = auth.uid());
create policy payments_void on payments for update to authenticated
  using (app.has_permission('cobros.anular'));

create policy payment_allocations_read on payment_allocations for select to authenticated
  using (app.has_permission('cobros.ver_todos') or app.has_permission('cobros.registrar'));
create policy payment_allocations_insert on payment_allocations for insert to authenticated
  with check (app.has_permission('cobros.registrar'));

-- Egresos, liquidaciones, bancos: solo administración (escritura) y gerencia (lectura).
do $$
declare t text;
begin
  foreach t in array array['expenses','outgoing_payments','income_records','transfers',
                           'bank_reconciliations','service_direct_costs']
  loop
    execute format('create policy %I_read on %I for select to authenticated
                    using (app.has_permission(''finanzas.ver''))', t, t);
    execute format('create policy %I_insert on %I for insert to authenticated
                    with check (app.has_permission(''finanzas.registrar''))', t, t);
    execute format('create policy %I_update on %I for update to authenticated
                    using (app.has_permission(''finanzas.anular''))', t, t);
  end loop;
  foreach t in array array['professionals','professional_participations','professional_settlements','settlement_details']
  loop
    execute format('create policy %I_read on %I for select to authenticated
                    using (app.has_permission(''honorarios.ver''))', t, t);
    execute format('create policy %I_insert on %I for insert to authenticated
                    with check (app.has_permission(''honorarios.gestionar''))', t, t);
    execute format('create policy %I_update on %I for update to authenticated
                    using (app.has_permission(''honorarios.gestionar''))', t, t);
  end loop;
end $$;

-- Libro y cierres.
create policy cash_movements_read on cash_movements for select to authenticated
  using (app.has_permission('finanzas.ver')
         or (app.has_permission('caja.operar') and created_by = auth.uid() and movement_date = current_date));
create policy cash_movements_insert on cash_movements for insert to authenticated
  with check (app.has_permission('caja.operar') or app.has_permission('finanzas.registrar'));

create policy cash_sessions_rw on cash_sessions for all to authenticated
  using (app.has_permission('finanzas.ver') or opened_by = auth.uid())
  with check (app.has_permission('caja.operar'));

create policy daily_closings_read on daily_closings for select to authenticated
  using (app.has_permission('finanzas.ver') or closed_by = auth.uid());
create policy daily_closings_insert on daily_closings for insert to authenticated
  with check (app.has_permission('caja.operar'));
create policy daily_closings_review on daily_closings for update to authenticated
  using (app.has_permission('cierres.gestionar'));

create policy monthly_closings_read on monthly_closings for select to authenticated
  using (app.has_permission('finanzas.ver'));
create policy monthly_closings_insert on monthly_closings for insert to authenticated
  with check (app.has_permission('cierres.gestionar'));

create policy financial_periods_read on financial_periods for select to authenticated using (true);
create policy financial_periods_update on financial_periods for update to authenticated
  using (app.has_permission('cierres.gestionar'));

-- Pacientes y facturas.
create policy patients_read on patients for select to authenticated using (app.has_permission('produccion.ver'));
create policy patients_insert on patients for insert to authenticated with check (app.has_permission('produccion.registrar'));
create policy invoices_read on invoices for select to authenticated using (app.has_permission('produccion.ver'));
create policy invoices_insert on invoices for insert to authenticated with check (app.has_permission('facturas.emitir'));
create policy invoices_void on invoices for update to authenticated using (app.has_permission('facturas.anular'));
create policy invoice_lines_read on invoice_lines for select to authenticated using (app.has_permission('produccion.ver'));
create policy invoice_lines_insert on invoice_lines for insert to authenticated with check (app.has_permission('facturas.emitir'));

-- Seguridad y auditoría.
create policy users_self_read on users for select to authenticated
  using (id = auth.uid() or app.has_permission('usuarios.gestionar'));
create policy users_admin on users for all to authenticated
  using (app.has_permission('usuarios.gestionar')) with check (app.has_permission('usuarios.gestionar'));
do $$
declare t text;
begin
  foreach t in array array['roles','permissions','role_permissions','user_roles']
  loop
    execute format('create policy %I_read on %I for select to authenticated using (true)', t, t);
    execute format('create policy %I_admin on %I for insert to authenticated
                    with check (app.has_permission(''usuarios.gestionar''))', t, t);
  end loop;
end $$;
create policy audit_logs_read on audit_logs for select to authenticated using (app.has_permission('auditoria.ver'));
create policy attachments_read on attachments for select to authenticated
  using (uploaded_by = auth.uid() or app.has_permission('finanzas.ver'));
create policy attachments_insert on attachments for insert to authenticated with check (uploaded_by = auth.uid());
create policy correction_requests_read on correction_requests for select to authenticated
  using (requested_by = auth.uid() or app.has_permission('correcciones.resolver'));
create policy correction_requests_insert on correction_requests for insert to authenticated
  with check (requested_by = auth.uid());
create policy correction_requests_resolve on correction_requests for update to authenticated
  using (app.has_permission('correcciones.resolver'));
