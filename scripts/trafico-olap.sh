#!/usr/bin/env bash
#Genera trafico variado contra la API OLAP para que el dashboard <<API OLAP: rendimiento>> tenga curvas:
#consultas, drill-down, pivot, page y subtotales, con solicitudes repetidas (aciertos de cache) y nuevas (fallos) 
#
# bash scripts/trafico-olap.sh            #120 segundos
# bash scripts/trafico-olap.sh 300        #300 segundos
# BASE=http://otro-host:8080/api/v1/olap bash scripts/trafico-olap.sh
# DRY=1 bash scripts/trafico-olap.sh 1    #solo imprime las solicitudes, sin enviarlas
set -euo pipefail

BASE="${BASE:-http://localhost:8080/api/v1/olap}"
DURACION="${1:-120}"

post() {   #post <operacion> <cuerpo JSON>
    if [ "${DRY:-0}" = "1" ]; then
        printf '%s %s\n' "$1" "$2"
    else
        curl -s -o /dev/null -X POST "$BASE/$1" -H 'Content-Type: application/json' -d "$2" || true
    fi
}

enviadas=0
fin=$((SECONDS + DURACION))
echo "Enviando trafico a $BASE durante ${DURACION}s (Ctrl+C para detener)..."
while [ "$SECONDS" -lt "$fin" ]; do
    anio=$((2025 + RANDOM % 2))
    limite=$((5 + (RANDOM % 4) * 5))
    case $((RANDOM % 9)) in
        0) post consulta '{"filas":["fecha.anio","producto.categoria"],"medidas":["ventas","unidades"]}' ;;
        1) post consulta "{\"filas\":[\"cliente.cliente\"],\"medidas\":[\"ventas\",\"pedidos\"],\"filtros\":[{\"atributo\":\"fecha.anio\",\"valores\":[\"$anio\"]}],\"orden\":[{\"campo\":\"ventas\",\"direccion\":\"desc\"}],\"limite\":$limite}" ;;
        2) post consulta '{"filas":["fecha.dia"],"medidas":["ventas","pedidos"]}' ;;
        3) post drill-down "{\"contexto\":{\"filas\":[\"fecha.anio\"],\"medidas\":[\"ventas\"]},\"dimension\":\"fecha\",\"miembro\":{\"fecha.anio\":\"$anio\"}}" ;;
        4) post pivot "{\"contexto\":{\"filas\":[\"producto.categoria\",\"fecha.trimestre\"],\"medidas\":[\"ventas\"],\"filtros\":[{\"atributo\":\"fecha.anio\",\"valores\":[\"$anio\"]}]},\"filas\":[\"producto.categoria\"],\"columnas\":[\"fecha.trimestre\"]}" ;;
        5) post page '{"contexto":{"filas":["producto.categoria"],"medidas":["ventas","unidades"]},"atributo":"canal.canal","valor":"Online"}' ;;
        6) post consulta '{"filas":["fecha.anio","canal.canal"],"medidas":["ventas"],"subtotales":true}' ;;
        7) post drill-across '{"contexto":{"filas":["fecha.anio"],"medidas":["ventas"]},"atributo":"canal.canal"}' ;;
        8) post consulta '{"medidas":["ventas","unidades","pedidos","lineas","ticket_promedio"]}' ;;
    esac
    enviadas=$((enviadas + 1))
    sleep "0.$((RANDOM % 5 + 1))"
done
echo "Listo: $enviadas solicitudes enviadas."
