# Arquitectura general — Sistema Financiero CMLA

**Estado:** DISEÑADO (Fase 1). Nada de esto está implementado ni desplegado todavía.

## 1. Propósito

Aplicación web para Centro Médico Los Andes (Panamá, USD) que controla producción médica y odontológica, cobros, egresos, honorarios, caja, bancos y rentabilidad. No es solo un registro: su salida principal son indicadores gerenciales confiables y auditables.

Tres principios guían todo el diseño:

1. **Producción, cobro y utilidad son cosas distintas.** Un servicio realizado no es dinero recibido, y la utilidad no es dinero disponible.
2. **Cada cifra tiene un solo origen.** Ningún monto se registra dos veces; los totales se calculan desde el origen.
3. **Nada se borra ni se cambia en silencio.** Se anula con motivo, se corrige con reverso y todo queda en auditoría.

## 2. Vista de alto nivel

```mermaid
flowchart LR
  subgraph Usuarios
    R[Recepción]:::u
    A[Administración]:::u
    G[Gerencia]:::u
    S[Admin. del sistema]:::u
  end
  subgraph App["Next.js (App Router) en Vercel"]
    UI[Interfaz React<br/>Tailwind + shadcn/ui + Recharts]
    SA[Server Actions / Route Handlers<br/>validación Zod]
    SV[Servicios de dominio]
    FE[Motor financiero<br/>funciones puras + Vitest]
    RP[Reportes<br/>ExcelJS + PDF]
  end
  subgraph Supabase
    AU[Auth]
    DB[(PostgreSQL<br/>RLS + triggers + vistas)]
    ST[Storage privado<br/>comprobantes]
  end
  R & A & G & S --> UI
  UI --> SA --> SV --> FE
  SV --> DB
  SA --> AU
  SV --> ST
  RP --> SV
  classDef u fill:#E7EEF8,stroke:#0D448F,color:#0D448F
```

## 3. Capas y responsabilidades

| Capa | Dónde vive | Qué hace | Qué NO hace |
|---|---|---|---|
| Interfaz | `src/app`, `src/components` | Pantallas, formularios (React Hook Form + Zod), gráficas | No calcula montos financieros ni decide permisos |
| Acciones del servidor | `src/app/**/actions.ts` | Recibe formularios, valida con Zod, llama servicios | No contiene SQL ni fórmulas |
| Servicios de dominio | `src/server/services` | Casos de uso: registrar producción, aplicar cobro, liquidar, cerrar día | No dibuja interfaz |
| Motor financiero | `src/domain/finance` | Fórmulas puras, sin base de datos, 100% probadas | No accede a red ni a BD |
| Acceso a datos | `src/server/repositories` | Consultas tipadas a Supabase | No contiene reglas de negocio |
| Base de datos | `supabase/migrations` | Integridad, RLS, snapshot de participaciones, auditoría, bloqueo de períodos | — |

La base de datos es la **última línea de defensa**: aunque falle una validación de la aplicación, los triggers y restricciones impiden duplicados, borrados, cobros mayores al saldo y escrituras en meses cerrados.

## 4. Estructura del repositorio propuesta

```
cmla-financiero/
├─ docs/                       ← estos documentos
├─ supabase/
│  ├─ migrations/              ← 001_schema, 002_catalogos, ...
│  ├─ tests/                   ← pruebas SQL de reglas (pgTAP o scripts)
│  └─ seed.dev.sql             ← datos ficticios SOLO para desarrollo
├─ src/
│  ├─ app/
│  │  ├─ (auth)/login
│  │  └─ (app)/
│  │     ├─ dashboard/
│  │     ├─ produccion/        ← registro y consulta
│  │     ├─ cobros/
│  │     ├─ egresos/
│  │     ├─ profesionales/     ← fichas, participaciones, rentabilidad
│  │     ├─ honorarios/        ← liquidaciones
│  │     ├─ caja/              ← turnos, cierre diario
│  │     ├─ bancos/            ← cuentas, transferencias, conciliación
│  │     ├─ cuentas/           ← por cobrar / por pagar
│  │     ├─ cierres/           ← consolidado y cierre mensual
│  │     ├─ reportes/
│  │     ├─ auditoria/
│  │     └─ configuracion/
│  ├─ components/ (ui/, charts/, forms/, layout/)
│  ├─ domain/finance/          ← motor financiero puro
│  ├─ server/ (services/, repositories/, auth/)
│  ├─ lib/ (money.ts, dates.ts, permissions.ts, supabase/)
│  └─ types/database.ts        ← generado desde Supabase
├─ tests/ (unit/, e2e/)        ← Vitest y Playwright
└─ .env.example
```

## 5. Módulos y su relación con las tablas

| # | Módulo | Tablas / vistas principales |
|---|---|---|
| 1 | Dashboard general | vistas de resultados, `v_production_detail_status`, `v_account_balances` |
| 2 | Registro de ingresos | `production_records`, `production_details`, `payments`, `payment_allocations`, `income_records` |
| 3 | Registro de egresos | `expenses`, `outgoing_payments`, `financial_categories` |
| 4–6 | Producción médica, odontológica y por profesional | `production_*`, `specialties`, `services` |
| 7–8 | Gestión de médicos, especialistas y odontólogos | `professionals` |
| 9 | Honorarios | `professional_participations`, montos congelados en `production_details` |
| 10 | Liquidaciones | `professional_settlements`, `settlement_details`, `outgoing_payments` |
| 11 | Caja | `cash_sessions`, `cash_movements`, `daily_closings` |
| 12 | Bancos y medios de pago | `financial_accounts`, `transfers`, `bank_reconciliations` |
| 13 | Cuentas por cobrar | vista `accounts_receivable` |
| 14 | Cuentas por pagar | vista `accounts_payable` |
| 15 | Cierre diario | `daily_closings`, `cash_sessions` |
| 16–17 | Consolidado mensual y balance | `financial_periods`, `monthly_closings` |
| 18 | Reportes PDF y Excel | servicios de reportes sobre las vistas |
| 19 | Auditoría | `audit_logs`, `correction_requests` |
| 20 | Configuración | `users`, `roles`, `permissions`, catálogos |

## 6. Flujo principal: de la atención al balance

```mermaid
sequenceDiagram
  participant Rec as Recepción
  participant App as App (servidor)
  participant DB as PostgreSQL
  Rec->>App: Registra atención y servicios
  App->>DB: insert production_records / production_details
  DB-->>DB: trigger congela regla de participación,<br/>honorario, parte clínica y costo directo
  Rec->>App: Registra cobro (total o parcial)
  App->>DB: insert payments + payment_allocations + cash_movements
  DB-->>DB: valida que no exceda el saldo pendiente
  Note over DB: Pendiente = neto − cobrado (vista, no se guarda)
  Rec->>App: Cierre de turno (conteo)
  App->>DB: cash_sessions.counted_amount, diferencia
  participant Adm as Administración
  Adm->>App: Revisa cierre diario, registra egresos, liquida honorarios
  Adm->>App: Cierra el mes
  App->>DB: monthly_closings (snapshot) + período "cerrado"
```

## 7. Decisiones de arquitectura

| Decisión | Motivo |
|---|---|
| Next.js con Server Actions; la clave `service_role` nunca llega al navegador | Las escrituras pasan por el servidor y por RLS |
| Lógica financiera en funciones puras de TypeScript **y** reglas críticas también en la BD | Las fórmulas se prueban con Vitest; la BD garantiza integridad aunque haya un error en la app |
| Montos en `NUMERIC(14,2)` en BD y en centavos enteros en TypeScript | Evita errores de punto flotante (0.1 + 0.2) |
| Participación calculada y **congelada** al registrar el servicio | Cambiar un porcentaje no altera la historia |
| Cuentas por cobrar/pagar como **vistas** derivadas | Evita que dos tablas digan cosas distintas |
| Libro `cash_movements` de solo inserción con reversos | Trazabilidad de todo el dinero |
| Períodos mensuales con estado `cerrado` | Los números de un mes cerrado no cambian |
| Datos de pacientes mínimos (expediente, nombre, cédula) | Minimización: el sistema es financiero, no clínico |
| Dos proyectos Supabase: `cmla-dev` y `cmla-prod` | Separación de pruebas y producción |

## 8. Ambientes y despliegue

| Ambiente | Base de datos | Datos | Uso |
|---|---|---|---|
| Local | PostgreSQL / Supabase CLI | Ficticios | Desarrollo y pruebas automáticas |
| Pruebas (staging) | Proyecto Supabase `cmla-dev` | Ficticios | Revisión con el usuario |
| Producción | Proyecto Supabase `cmla-prod` | Reales | Operación; migraciones solo con autorización |

Variables de entorno previstas (`.env.example`): `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (solo servidor), `APP_TIMEZONE=America/Panama`, `APP_CURRENCY=USD`.

Zona horaria: todas las fechas de negocio (atención, cobro, cierre) se guardan como `date` en hora de Panamá (UTC−5, sin horario de verano).

## 9. Lo que queda fuera del alcance

- **Factura electrónica fiscal.** El sistema guarda el número fiscal, pero no sustituye al proveedor de factura electrónica de la clínica. Integrarlo sería una fase aparte.
- **Contabilidad formal** (libro diario, balance general con activos y pasivos completos, depreciación). El "balance financiero" de este sistema es gerencial: estado de resultados, flujo de caja, cuentas por cobrar y por pagar. La contabilidad formal sigue con el contador.
- **Historia clínica.** No se guardan diagnósticos ni datos clínicos.
