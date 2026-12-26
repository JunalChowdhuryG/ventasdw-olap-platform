#!/usr/bin/env bash
#Restaura el Data Warehouse desde un respaldo hecho con scripts/backup-dwh.sh.
#
#bash scripts/restore-dwh.sh backups/dwh_20261006_030000.dump
#FORCE=1 bash scripts/restore-dwh.sh <archivo>     #sin pedir confirmacion
#
#REEMPLAZA los esquemas dwh, stg y etl (y el historial de Flyway) por los del respaldo, dentro de una sola
#transaccion: o se restaura todo o no cambia nada 
# docker compose --profile apps stop etl-service olap-api 
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -f .env ]; then set -a; . ./.env; set +a; fi

archivo="${1:-}"
if [ -z "$archivo" ] || [ ! -f "$archivo" ]; then
    echo "Uso: bash scripts/restore-dwh.sh <archivo.dump>" >&2
    exit 2
fi
USUARIO="${DWH_OWNER_USER:-dwh}"
BASE="${DWH_DB:-dwh}"
PG_EXEC="${PG_EXEC-docker compose exec -T postgres-dwh}"

if [ "${FORCE:-0}" != "1" ]; then
    echo "Esto REEMPLAZA el contenido de la base '$BASE' con el de $archivo."
    read -r -p "¿Continuar? [s/N] " r
    case "$r" in s|S|si|SI|si|Si) ;; *) echo "Cancelado."; exit 1 ;; esac
fi

echo "Restaurando $archivo en '$BASE' ..."
sql="$(mktemp)"
trap 'rm -f "$sql"' EXIT
#1) Se convierte el respaldo a SQL. Si el archivo esta dañado, falla aqui y la base no se toca.
if ! $PG_EXEC pg_restore --no-owner -f - < "$archivo" > "$sql"; then
    echo "ERROR: no se pudo leer el respaldo; la base no se modifico." >&2
    exit 1
fi
#2) Una sola transaccion: se eliminan los esquemas actuales y se recrean desde el respaldo
{
    echo "SET client_min_messages = warning;"
    echo "DROP SCHEMA IF EXISTS dwh, stg, etl CASCADE;"
    echo "DROP TABLE IF EXISTS public.flyway_schema_history;"
    cat "$sql"
} | $PG_EXEC psql -U "$USUARIO" -d "$BASE" -v ON_ERROR_STOP=1 --single-transaction -q -o /dev/null
echo "Restauracion completa."
