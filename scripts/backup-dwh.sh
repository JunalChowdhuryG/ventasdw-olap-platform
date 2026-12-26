#!/usr/bin/env bash
#Respaldo del Data Warehouse con pg_dump (formato personalizado, comprimido).
#
# bash scripts/backup-dwh.sh                  #crea backups/dwh_AAAAMMDD_HHMMSS.dump
# BACKUP_DIR=/mnt/respaldos BACKUP_CONSERVAR=14 bash scripts/backup-dwh.sh
#
#Por defecto ejecuta pg_dump dentro del contenedor postgres-dwh. Para programarlo a diario (cron):
# 0 3 * * *  cd /ruta/a/ventas-dw && bash scripts/backup-dwh.sh >> backups/backup.log 2>&1
#Variables: DWH_OWNER_USER (por defecto dwh), DWH_DB (dwh), BACKUP_DIR (backups), BACKUP_CONSERVAR (7),
#PG_EXEC (prefijo del comando; vacio para usar pg_dump local).
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -f .env ]; then set -a; . ./.env; set +a; fi

USUARIO="${DWH_OWNER_USER:-dwh}"
BASE="${DWH_DB:-dwh}"
DESTINO="${BACKUP_DIR:-backups}"
CONSERVAR="${BACKUP_CONSERVAR:-7}"
PG_EXEC="${PG_EXEC-docker compose exec -T postgres-dwh}"

mkdir -p "$DESTINO"
archivo="$DESTINO/dwh_$(date +%Y%m%d_%H%M%S).dump"
echo "Respaldando la base '$BASE' en $archivo ..."
#Se escribe a un archivo temporal y se renombra al final: nunca queda un respaldo a medias
$PG_EXEC pg_dump -U "$USUARIO" -d "$BASE" -Fc --no-owner > "$archivo.tmp"
#Verificacion: el archivo debe poder leerse y listar su contenido
if ! $PG_EXEC pg_restore --list < "$archivo.tmp" > /dev/null; then
    rm -f "$archivo.tmp"
    echo "ERROR: el respaldo generado no es legible; se descarto." >&2
    exit 1
fi
mv "$archivo.tmp" "$archivo"
echo "Listo: $(du -h "$archivo" | cut -f1) ($archivo)"

#Rotacion: se conservan solo los ultimos N respaldos
n=0
for f in $(ls -1t "$DESTINO"/dwh_*.dump 2>/dev/null); do
    n=$((n + 1))
    if [ "$n" -gt "$CONSERVAR" ]; then
        rm -f "$f"
        echo "Se elimino el respaldo antiguo $f"
    fi
done
