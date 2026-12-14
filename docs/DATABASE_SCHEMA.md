# Esquema de base de datos — Sistema Financiero CMLA

**Estado:** DISEÑADO y VALIDADO en un PostgreSQL 16 local y desechable (36 de 36 pruebas de reglas pasan).
**No ejecutado** en Supabase ni en ninguna infraestructura real. Hacerlo requiere autorización.

Archivos:
- `supabase/migrations/0001_schema.sql` — tablas, restricciones, índices, triggers, vistas y políticas RLS.
- `supabase/migrations/0002_catalogos_iniciales.sql` — roles, permisos, especialidades, rubros y participaciones iniciales. Sin datos reales.
- `supabase/tests/010_pruebas_reglas.sql` — pruebas con datos ficticios.

## 1. Diagrama entidad-relación

```mermaid
erDiagram
  specialties ||--o{ services : agrupa
  financial_categories ||--o{ services : "rubro de ingreso"
  services ||--o{ service_prices : "tarifa vigente"
  services ||--o{ service_direct_costs : "costo directo"
  specialties ||--o{ professionals : "especialidad principal"
  professionals ||--o{ professional_participations : "regla propia"
  specialties ||--o{ professional_participations : "regla por área"
  services ||--o{ professional_participations : "regla por servicio"

  professionals ||--o{ production_records : atiende
  payers ||--o{ production_records : paga
  patients ||--o{ production_records : recibe
  production_records ||--|{ production_details : contiene
  services ||--o{ production_details : "servicio realizado"
  professional_participations ||--o{ production_details : "regla congelada"

  invoices ||--|{ invoice_lines : contiene
  production_details ||--o| invoice_lines : "se factura"
  payments ||--|{ payment_allocations : "se aplica a"
  production_details ||--o{ payment_allocations : "se cobra"
  financial_accounts ||--o{ payments : recibe

  professionals ||--o{ professional_settlements : liquida
  professional_settlements ||--|{ settlement_details : detalla
  production_details ||--o{ settlement_details : "honorario"
  payment_allocations ||--o| settlement_details : "si base = cobro"

  financial_categories ||--o{ expenses : clasifica
  expenses ||--o{ outgoing_payments : "se paga"
  professional_settlements ||--o{ outgoing_payments : "se paga"

  financial_accounts ||--o{ cash_movements : libro
  payments ||--o{ cash_movements : origina
  outgoing_payments ||--o| cash_movements : origina
  income_records ||--o| cash_movements : origina
  transfers ||--|{ cash_movements : "salida + entrada"
  financial_accounts ||--o{ cash_sessions : turnos
  financial_accounts ||--o{ daily_closings : cierra
  financial_accounts ||--o{ bank_reconciliations : concilia
  financial_periods ||--o| monthly_closings : consolida

  users ||--o{ user_roles : tiene
  roles ||--o{ user_roles : asigna
  roles ||--o{ role_permissions : otorga
  permissions ||--o{ role_permissions : incluye
```

## 2. Tablas por grupo

### Seguridad
| Tabla | Propósito |
|---|---|
| `users` | Perfil del usuario, enlazado a Supabase Auth |
| `roles`, `permissions`, `role_permissions`, `user_roles` | Control de acceso por permisos (ver SECURITY.md) |

### Catálogos
| Tabla | Propósito | Reglas clave |
|---|---|---|
| `specialties` | Áreas: medicina general, odontología, laboratorio, salud ocupacional… | — |
| `services` | Servicios que se realizan | Cada servicio pertenece a una especialidad y a un rubro de ingreso |
| `service_prices` | Tarifa por servicio y tipo de pagador, con vigencia | No se pueden solapar vigencias |
| `service_direct_costs` | Costo directo atribuible por unidad (insumos, reactivos) | Con vigencia |
| `financial_categories` | Rubros de ingreso y egreso | Todo egreso tiene clase (costo directo, gasto operativo, inversión…) |
| `payers` | Particular, empresa, aseguradora, convenio | Días de crédito para cuentas por cobrar |
| `patients` | Expediente, nombre, cédula | **Sin datos clínicos** |

### Profesionales y participaciones
| Tabla | Propósito | Reglas clave |
|---|---|---|
| `professionals` | Ficha del profesional | Tipo, modalidad de contratación, fecha de ingreso, activo/inactivo |
| `professional_participations` | Reglas de reparto con vigencia | Alcance por profesional, especialidad y/o servicio; no se solapan; guardan el motivo del cambio |

### Producción y cobros
| Tabla | Propósito | Reglas clave |
|---|---|---|
| `production_records` | Una atención (fecha, profesional, paciente, pagador) | Se anula con motivo, no se borra |
| `production_details` | Cada servicio realizado | Bruto y neto calculados; honorario, parte clínica y costo directo **congelados** por trigger; montos no editables |
| `invoices`, `invoice_lines` | Facturación | Un servicio solo en una factura vigente |
| `payments` | Dinero recibido | Bruto, comisión y neto; comprobante único; referencia electrónica única por cuenta |
| `payment_allocations` | A qué servicio se aplica cada cobro | No puede exceder el saldo del servicio ni el monto del pago |
| `income_records` | Ingresos que **no** vienen de producción (alquiler de consultorio, intereses) | Evita mezclar con la producción |

### Egresos y honorarios
| Tabla | Propósito | Reglas clave |
|---|---|---|
| `expenses` | Egreso devengado (factura del proveedor) | No se duplica la misma factura (RUC + número) |
| `professional_settlements` | Liquidación de honorarios por período | Ajustes exigen nota |
| `settlement_details` | Servicios o cobros incluidos en la liquidación | Un servicio o cobro no se liquida dos veces |
| `outgoing_payments` | Pago a proveedor **o** a profesional | Exactamente uno de los dos |

### Dinero, cierres y auditoría
| Tabla | Propósito | Reglas clave |
|---|---|---|
| `financial_accounts` | Caja efectivo, Yappy, banco, ACH, tarjetas | % de comisión configurable |
| `cash_movements` | **Libro de movimientos** | Solo inserción; un movimiento por origen; correcciones por reverso |
| `transfers` | Entre cuentas propias | Genera salida + entrada; no es ingreso ni gasto |
| `cash_sessions` | Turnos de caja | Un turno abierto por cuenta |
| `daily_closings` | Cierre diario por cuenta | Diferencia calculada; si hay diferencia, nota obligatoria |
| `bank_reconciliations` | Conciliación con estado de cuenta | Diferencia calculada |
| `financial_periods`, `monthly_closings` | Meses y su consolidado congelado | Mes cerrado = no se registra ni modifica nada con esa fecha |
| `audit_logs` | Antes y después de cada cambio, quién y cuándo | Solo inserción |
| `attachments` | Comprobantes en Storage privado | Máximo 10 MB |
| `correction_requests` | Recepción solicita, administración resuelve | — |

### Vistas (calculadas, no duplican datos)
| Vista | Qué muestra |
|---|---|
| `v_production_detail_status` | Por servicio: neto, cobrado, pendiente, estado (pendiente / parcial / cobrado), facturado |
| `produccion_operativa()` | Producción para recepción, **sin** honorarios, participación ni costos |
| `accounts_receivable` | Saldos pendientes por pagador, con días de atraso |
| `accounts_payable` | Proveedores y honorarios aprobados pendientes de pago |
| `v_account_balances` | Saldo de cada cuenta según el libro |

## 3. Correspondencia con la lista de tablas de la especificación

Todas las tablas pedidas existen con el mismo nombre, con dos ajustes deliberados:

- `accounts_receivable` y `accounts_payable` son **vistas** y no tablas, para que el saldo pendiente nunca difiera del origen (servicios menos cobros, facturas menos pagos).
- Se agregaron tablas necesarias para cumplir las reglas: `user_roles`, `role_permissions`, `payers`, `patients`, `invoice_lines`, `payment_allocations`, `service_direct_costs`, `outgoing_payments`, `transfers`, `cash_sessions`, `bank_reconciliations`, `correction_requests`.

## 4. Convenciones

- Montos `NUMERIC(14,2)`, porcentajes `NUMERIC(5,2)`, cantidades `NUMERIC(10,2)`.
- Claves `uuid` en tablas transaccionales; `serial` en catálogos.
- Toda tabla operativa tiene `created_by`, `created_at` y trigger de auditoría.
- Prohibido `DELETE` (trigger) en todas las tablas; se usa `status = 'anulado'` con `void_reason`.
- Índices por fecha, profesional, especialidad, cuenta y categoría para los filtros del Dashboard.
