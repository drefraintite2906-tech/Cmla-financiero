-- =============================================================================
-- CMLA — Catálogos iniciales (FASE 1, DISEÑO)
-- Solo estructura y configuración aprobada en la especificación.
-- NO contiene tarifas, profesionales, pacientes ni montos reales: se cargan en la implementación.
-- =============================================================================

-- ---------------------------------------------------------------- Roles
insert into roles(code, name) values
  ('recepcion',      'Recepción'),
  ('administracion', 'Administración'),
  ('gerencia',       'Gerencia'),
  ('admin_sistema',  'Administrador del sistema');

-- ---------------------------------------------------------------- Permisos
insert into permissions(code, description) values
  ('produccion.registrar',   'Registrar atenciones y servicios realizados'),
  ('produccion.ver',         'Consultar producción y pacientes'),
  ('produccion.anular',      'Anular servicios registrados (con motivo)'),
  ('cobros.registrar',       'Registrar cobros y emitir comprobantes'),
  ('cobros.ver_todos',       'Consultar todos los cobros (no solo los propios del día)'),
  ('cobros.anular',          'Anular cobros (con motivo)'),
  ('facturas.emitir',        'Emitir facturas'),
  ('facturas.anular',        'Anular facturas'),
  ('caja.operar',            'Abrir y cerrar turno de caja, cierre de turno'),
  ('finanzas.ver',           'Consultar egresos, bancos, saldos y resultados'),
  ('finanzas.registrar',     'Registrar egresos, otros ingresos, pagos y transferencias'),
  ('finanzas.anular',        'Anular egresos y pagos (con motivo)'),
  ('honorarios.ver',         'Consultar profesionales, participaciones y liquidaciones'),
  ('honorarios.gestionar',   'Gestionar profesionales, participaciones y liquidaciones'),
  ('cierres.gestionar',      'Revisar cierres diarios, conciliar y cerrar el mes'),
  ('rentabilidad.ver',       'Consultar rentabilidad por profesional y servicio'),
  ('reportes.exportar',      'Exportar reportes PDF y Excel'),
  ('catalogos.gestionar',    'Gestionar servicios, tarifas, rubros, pagadores y cuentas'),
  ('usuarios.gestionar',     'Gestionar usuarios, roles y permisos'),
  ('auditoria.ver',          'Consultar la bitácora de auditoría'),
  ('correcciones.resolver',  'Resolver solicitudes de corrección');

insert into role_permissions(role_id, permission_id)
select r.id, p.id from roles r join permissions p on
  (r.code = 'recepcion' and p.code in
     ('produccion.registrar','produccion.ver','cobros.registrar','caja.operar'))
  or (r.code = 'administracion' and p.code in
     ('produccion.registrar','produccion.ver','produccion.anular','cobros.registrar','cobros.ver_todos',
      'cobros.anular','facturas.emitir','facturas.anular','caja.operar','finanzas.ver','finanzas.registrar',
      'finanzas.anular','honorarios.ver','honorarios.gestionar','cierres.gestionar','rentabilidad.ver',
      'reportes.exportar','correcciones.resolver','auditoria.ver','catalogos.gestionar'))
  or (r.code = 'gerencia' and p.code in
     ('produccion.ver','cobros.ver_todos','finanzas.ver','honorarios.ver','rentabilidad.ver',
      'reportes.exportar','auditoria.ver'))
  or (r.code = 'admin_sistema' and p.code in
     ('catalogos.gestionar','usuarios.gestionar','auditoria.ver'));

-- ---------------------------------------------------------------- Especialidades / áreas
insert into specialties(code, name, area) values
  ('MG',   'Medicina general',      'medica'),
  ('ESP',  'Especialidades',        'medica'),
  ('ODO',  'Odontología',           'odontologica'),
  ('ORTO', 'Ortodoncia',            'odontologica'),
  ('LAB',  'Laboratorio',           'diagnostica'),
  ('US',   'Ultrasonido',           'diagnostica'),
  ('ECG',  'Electrocardiograma',    'diagnostica'),
  ('PROC', 'Procedimientos',        'medica'),
  ('CIR',  'Cirugía menor',         'medica'),
  ('INY',  'Inyectables',           'medica'),
  ('CERT', 'Certificados',          'medica'),
  ('PSI',  'Psicología',            'salud_mental'),
  ('PSIQ', 'Psiquiatría',           'salud_mental'),
  ('ORT',  'Ortopedia',             'medica'),
  ('SO',   'Salud ocupacional',     'ocupacional'),
  ('OTR',  'Otros',                 'otra');

-- ---------------------------------------------------------------- Rubros de INGRESO
insert into financial_categories(code, name, kind, is_system) values
  ('I-MG',   'Medicina general',     'ingreso', true),
  ('I-ESP',  'Especialidades',       'ingreso', true),
  ('I-ODO',  'Odontología',          'ingreso', true),
  ('I-ORTO', 'Ortodoncia',           'ingreso', true),
  ('I-LAB',  'Laboratorio',          'ingreso', true),
  ('I-US',   'Ultrasonido',          'ingreso', true),
  ('I-ECG',  'Electrocardiograma',   'ingreso', true),
  ('I-PROC', 'Procedimientos',       'ingreso', true),
  ('I-CIR',  'Cirugía menor',        'ingreso', true),
  ('I-INY',  'Inyectables',          'ingreso', true),
  ('I-CERT', 'Certificados',         'ingreso', true),
  ('I-PSI',  'Psicología',           'ingreso', true),
  ('I-PSIQ', 'Psiquiatría',          'ingreso', true),
  ('I-ORT',  'Ortopedia',            'ingreso', true),
  ('I-SO',   'Salud ocupacional',    'ingreso', true),
  ('I-OTR',  'Otros servicios',      'ingreso', true),
  -- ingresos no derivados de la producción (tabla income_records)
  ('I-ALQ',  'Alquiler de consultorios',   'ingreso', false),
  ('I-INT',  'Intereses bancarios',        'ingreso', false),
  ('I-OTRO', 'Otros ingresos no operativos','ingreso', false);

-- ---------------------------------------------------------------- Rubros de EGRESO
insert into financial_categories(code, name, kind, expense_class, in_income_statement, is_system) values
  ('E-HON-MED', 'Honorarios médicos (no originados en producción)',      'egreso', 'honorario',        true,  true),
  ('E-HON-ODO', 'Honorarios odontológicos (no originados en producción)','egreso', 'honorario',        true,  true),
  ('E-HON-ESP', 'Honorarios especialistas (no originados en producción)','egreso', 'honorario',        true,  true),
  ('E-LABEXT',  'Laboratorio externo',        'egreso', 'costo_directo',    true,  true),
  ('E-INSMED',  'Insumos médicos',            'egreso', 'costo_directo',    true,  true),
  ('E-MATODO',  'Material odontológico',      'egreso', 'costo_directo',    true,  true),
  ('E-MEDIC',   'Medicamentos',               'egreso', 'costo_directo',    true,  true),
  ('E-PLAN',    'Planilla',                   'egreso', 'gasto_operativo',  true,  true),
  ('E-CSS',     'CSS (cuota patronal)',       'egreso', 'gasto_operativo',  true,  true),
  ('E-PREST',   'Prestaciones laborales',     'egreso', 'gasto_operativo',  true,  true),
  ('E-ALQ',     'Alquiler',                   'egreso', 'gasto_operativo',  true,  true),
  ('E-ELEC',    'Electricidad',               'egreso', 'gasto_operativo',  true,  true),
  ('E-AGUA',    'Agua',                       'egreso', 'gasto_operativo',  true,  true),
  ('E-INET',    'Internet y telefonía',       'egreso', 'gasto_operativo',  true,  true),
  ('E-MANT',    'Mantenimiento',              'egreso', 'gasto_operativo',  true,  true),
  ('E-LIMP',    'Limpieza',                   'egreso', 'gasto_operativo',  true,  true),
  ('E-PUBL',    'Publicidad',                 'egreso', 'gasto_operativo',  true,  true),
  ('E-TEC',     'Tecnología y software',      'egreso', 'gasto_operativo',  true,  true),
  ('E-PAPEL',   'Papelería',                  'egreso', 'gasto_operativo',  true,  true),
  ('E-BANC',    'Gastos y comisiones bancarias','egreso','gasto_financiero', true,  true),
  ('E-INTERES', 'Intereses de préstamos',     'egreso', 'gasto_financiero', true,  true),
  ('E-IMP-OP',  'Impuestos y tasas operativas (aviso de operación, municipales)','egreso','gasto_operativo', true, true),
  ('E-IMP-RTA', 'Impuesto sobre la renta',    'egreso', 'impuesto',         true,  true),
  ('E-EQUIPO',  'Equipos médicos',            'egreso', 'inversion',        false, true),
  ('E-INVERS',  'Otras inversiones',          'egreso', 'inversion',        false, true),
  ('E-CAPITAL', 'Obligaciones financieras (abono a capital)', 'egreso', 'financiamiento', false, true),
  ('E-RETIRO',  'Retiros de propietarios',    'egreso', 'patrimonial',      false, true),
  ('E-OTROS',   'Otros gastos',               'egreso', 'gasto_operativo',  true,  true);

-- ---------------------------------------------------------------- Pagador por defecto
insert into payers(payer_type, name, credit_days) values ('particular', 'Paciente particular', 0);

-- ---------------------------------------------------------------- Participaciones iniciales (editables)
-- Vigencia desde la fecha de implementación. Base de liquidación: al COBRO (confirmado por el Dr. Efraín, 2026-12-14).
insert into professional_participations(specialty_id, mode, professional_pct, settlement_basis, valid_from, reason)
select id, 'porcentaje', 50.00, 'cobro', current_date, 'Configuración inicial aprobada: odontología 50% clínica / 50% profesional'
  from specialties where code = 'ODO';
insert into professional_participations(specialty_id, mode, professional_pct, settlement_basis, valid_from, reason)
select id, 'porcentaje', 30.00, 'cobro', current_date, 'Configuración inicial aprobada: ortodoncia 70% clínica / 30% profesional'
  from specialties where code = 'ORTO';
