#!/bin/bash
# Recrea una base PostgreSQL local y desechable y ejecuta esquema + catálogos + pruebas de reglas.
# Uso: PGHOST=/tmp PGPORT=5499 PGUSER=postgres scripts/validar_db.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DB="${TEST_DB:-cmla_test}"
psql -q -c "drop database if exists $DB" -c "create database $DB"
for f in "$ROOT/supabase/tests/000_stub_supabase.sql" \
         "$ROOT/supabase/migrations/0001_schema.sql" \
         "$ROOT/supabase/migrations/0002_catalogos_iniciales.sql" \
         "$ROOT/supabase/migrations/0003_produccion_operativa_funcion.sql" \
         "$ROOT/supabase/migrations/0004_gerencia_gestiona_usuarios.sql" \
         "$ROOT/supabase/migrations/0005_profesionales_por_centro.sql" \
         "$ROOT/supabase/tests/010_pruebas_reglas.sql"; do
  psql -d "$DB" -v ON_ERROR_STOP=1 -q -f "$f"
done
