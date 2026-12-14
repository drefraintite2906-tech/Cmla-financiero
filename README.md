# Sistema Financiero — Centro Médico Los Andes (CMLA)

## Fase 1: Arquitectura y base de datos — APROBADA (14-dic-2026)

| Estado | Qué |
|---|---|
| **Diseñado** | Arquitectura, modelo entidad-relación, esquema de BD, catálogo de rubros, modelo de producción profesional, reglas financieras, matriz de permisos, diseño del Dashboard, plan técnico y plan de pruebas |
| **Validado (local)** | El esquema SQL se ejecutó en un PostgreSQL 16 local y desechable con datos ficticios: 36 de 36 verificaciones de reglas pasaron |
| **No implementado** | Aplicación web, autenticación, pantallas, reportes, Dashboard |
| **No desplegado** | Nada se ha ejecutado en Supabase ni en ninguna infraestructura real |

## Documentos (léase en este orden)

1. [ARCHITECTURE.md](docs/ARCHITECTURE.md): arquitectura general, capas, estructura del proyecto, ambientes
2. [DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md): diagrama entidad-relación y tablas
3. [CATALOGO_RUBROS.md](docs/CATALOGO_RUBROS.md): rubros de ingreso y egreso con su clasificación
4. [PRODUCTION_MODEL.md](docs/PRODUCTION_MODEL.md): producción y rentabilidad por profesional
5. [FINANCIAL_RULES.md](docs/FINANCIAL_RULES.md): fórmulas y reglas financieras
6. [SECURITY.md](docs/SECURITY.md): matriz de permisos, seguridad y privacidad
7. [DASHBOARD_DESIGN.md](docs/DASHBOARD_DESIGN.md): diseño visual del Dashboard
8. [IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md): fases, datos necesarios y decisiones pendientes
9. [TESTING_PLAN.md](docs/TESTING_PLAN.md): plan de pruebas y resultado de la Fase 1

## Base de datos

- `supabase/migrations/0001_schema.sql`: esquema completo (tablas, restricciones, índices, triggers, vistas, RLS)
- `supabase/migrations/0002_catalogos_iniciales.sql`: roles, permisos, especialidades, rubros y participaciones iniciales (sin datos reales)
- `supabase/tests/`: simulación mínima de Supabase y pruebas de reglas con datos ficticios
- `scripts/validar_db.sh`: recrea una base local y ejecuta todo

## Aplicación (Fase 2, en curso)

Next.js 16 + Supabase. Pantallas: inicio de sesión / solicitud de acceso, "pendiente de aprobación", inicio y *Usuarios y accesos* (Gerencia aprueba y asigna roles).

```bash
cp .env.example .env.local   # completar con la URL y la clave publicable de Supabase
npm install
npm run dev                  # http://localhost:3000
npm test                     # pruebas unitarias (Vitest)
npm run build
```

Base de datos de pruebas: proyecto Supabase `cmla-dev` (migraciones 0001 a 0004 aplicadas).

## Siguiente fase

Fase 2 (usuarios y permisos): pendiente de cuenta de Supabase y repositorio de GitHub.
