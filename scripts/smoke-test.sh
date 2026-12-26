#!/usr/bin/env bash
#Prueba de humo de extremo a extremo sobre la plataforma ya levantada (make apps-up):
#servicios sanos, historico cargado, ETL inicial, calidad (errores inyectados = detectados), API OLAP y cache.
#
#  make apps-up && bash scripts/smoke-test.sh
#Variables: ETL_URL (http://localhost:8081), OLAP_URL (http://localhost:8080), GRAFANA_URL (http://localhost:3000),
#           ESPERA_MAX (segundos de espera por cada condicion, 300).
set -euo pipefail

ETL_URL="${ETL_URL:-http://localhost:8081}"
OLAP_URL="${OLAP_URL:-http://localhost:8080}"
GRAFANA_URL="${GRAFANA_URL:-http://localhost:3000}"
ESPERA_MAX="${ESPERA_MAX:-300}"
GENERADOR_LISTO_CMD="${GENERADOR_LISTO_CMD:-docker compose logs oltp-generator 2>/dev/null | grep -q 'ist.rico cargado'}"

paso() { printf '\n== %s\n' "$1"; }
ok()   { printf '   ok: %s\n' "$1"; }
falla() { printf '   FALLA: %s\n' "$1" >&2; exit 1; }

esperar() {   #esperar <descripcion> <comando...>
    local desc="$1"; shift
    local limite=$((SECONDS + ESPERA_MAX))
    until eval "$*" >/dev/null 2>&1; do
        [ "$SECONDS" -lt "$limite" ] || falla "tiempo agotado esperando: $desc"
        sleep 3
    done
    ok "$desc"
}

json() {   #json <expresion Python sobre j> : lee JSON de la entrada estandar
    python -c "import sys, json; j = json.load(sys.stdin); $1"
}

paso "1. Servicios sanos"
esperar "etl-service responde UP" "curl -sf '$ETL_URL/actuator/health' | grep -Eq '\"status\" *: *\"UP\"'"
esperar "olap-api responde UP" "curl -sf '$OLAP_URL/actuator/health' | grep -Eq '\"status\" *: *\"UP\"'"
esperar "Grafana responde" "curl -sf '$GRAFANA_URL/api/health' | grep -q ok"

paso "2. El generador termino de cargar el historico"
esperar "historico cargado en el OLTP" "$GENERADOR_LISTO_CMD"

paso "3. ETL"
resp="$(curl -s -X POST "$ETL_URL/api/v1/etl/ejecutar")"
echo "$resp" | json "assert j['estado'] == 'EXITOSA', 'estado ' + str(j.get('estado')); assert j['tipoCarga'] == 'INCREMENTAL' or j['filasCargadas'] > 0, 'la carga inicial no cargo filas'; print('   ok: ETL', j['tipoCarga'], '- extraidas', j['filasExtraidas'], '- cargadas', j['filasCargadas'], '- rechazadas', j['filasRechazadas'])" \
    || falla "la ejecucion del ETL no fue exitosa: $resp"
echo "$resp" | json "assert j['tipoCarga'] in ('INICIAL', 'INCREMENTAL')" || falla "tipo de carga inesperado"

paso "4. Calidad: lo inyectado es igual a lo detectado"
curl -sf "$ETL_URL/api/v1/etl/calidad/comparacion-qa" | json "
filas = j
assert len(filas) > 0, 'sin datos de comparacion'
malas = [f for f in filas if f['inyectados'] != f['detectados']]
assert not malas, 'reglas con diferencias: ' + str(malas)
print('   ok:', len(filas), 'reglas comparadas, todas coinciden')" || falla "hay reglas donde lo inyectado no coincide con lo detectado"

paso "5. API OLAP y cache"
consulta='{"filas":["fecha.anio","producto.categoria"],"medidas":["ventas","unidades"]}'
curl -sf -X POST "$OLAP_URL/api/v1/olap/consulta" -H 'Content-Type: application/json' -d '{"filas":["fecha.anio"],"medidas":["ventas"]}' \
    | json "assert len(j['datos']) >= 1, 'sin datos'; assert float(j['datos'][0]['ventas']) > 0; print('   ok: consulta por año,', len(j['datos']), 'filas, origen', j['origen'])" \
    || falla "la consulta OLAP no devolvio datos"
curl -sf -X POST "$OLAP_URL/api/v1/olap/drill-down" -H 'Content-Type: application/json' \
    -d '{"contexto":{"filas":["fecha.anio"],"medidas":["ventas"]},"dimension":"fecha"}' \
    | json "assert j['contexto']['filas'] == ['fecha.anio', 'fecha.trimestre'], j['contexto']['filas']; print('   ok: drill-down a trimestre')" \
    || falla "el drill-down no funciono"
primera="$(curl -s -D - -o /dev/null -X POST "$OLAP_URL/api/v1/olap/consulta" -H 'Content-Type: application/json' -d "$consulta" | tr -d '\r' | grep -i '^x-cache' || true)"
segunda="$(curl -s -D - -o /dev/null -X POST "$OLAP_URL/api/v1/olap/consulta" -H 'Content-Type: application/json' -d "$consulta" | tr -d '\r' | grep -i '^x-cache' || true)"
case "$segunda" in *HIT*) ok "la segunda consulta identica sale de la cache ($segunda)" ;; *) falla "se esperaba X-Cache: HIT en la segunda consulta (llego: '$segunda'; primera: '$primera')" ;; esac

paso "6. Metricas"
curl -sf "$ETL_URL/actuator/prometheus" | grep -q '^etl_ejecuciones_total' && ok "etl-service publica etl_ejecuciones_total" || falla "falta la metrica etl_ejecuciones_total"
curl -sf "$OLAP_URL/actuator/prometheus" | grep -q '^olap_consultas_total' && ok "olap-api publica olap_consultas_total" || falla "falta la metrica olap_consultas_total"

printf '\nPrueba de humo completada: todo en orden.\n'
