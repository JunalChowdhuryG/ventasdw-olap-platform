# ETL (`etl-service`)

Un ejecucion hace, en este orden: **extraccion** a staging (maestros, lineas del OLTP y CSV nuevos),
**dimensiones** (SCD1 en geografia y empleado, SCD2 en producto y cliente), **reglas de calidad** sobre las
lineas, **carga de hechos** con claves sustitutas y **control** (watermarks y archivos procesados). Las cuatro
ultimas fases van en una sola transaccion: si algo falla, no cambia nada y el watermark no avanza.

- **Inicial / incremental / total:** el ETL decide solo entre inicial e incremental (segun `etl.control`).
  La incremental extrae por `updated_at` desde el watermark menos 5 minutos de solape; repetirla no cambia nada
  (las cargas son idempotentes). La total reconstruye el DWH desde cero.
- **Programacion:** todos los dias a la 1:30 (hora de Lima), configurable en `etl.cron`.
- **Cancelaciones:** un pedido que pasa a CANCELADO o DEVUELTO sale del DWH.

Reglas de calidad (cada excepcion queda en `etl.excepcion` con su regla y severidad):

| Regla | Severidad | Accion |
|---|---|---|
| `LINEA_DUPLICADA` | Advertencia | Se conserva el registro mas reciente |
| `CLAVE_NULA`, `FECHA_FUTURA`, `FECHA_FUERA_DE_RANGO`, `CANTIDAD_NO_POSITIVA`, `PRECIO_NO_IMPUTABLE` | Error | La linea no se carga |
| `PRECIO_NULO` | Corregido | Se imputa con el precio de lista y se registra |
| `PRODUCTO_NULO`, `PRODUCTO_INEXISTENTE`, `CLIENTE_NULO`, `CLIENTE_INEXISTENTE`, `EMPLEADO_INEXISTENTE` | Corregido | Se usa el miembro Desconocido (clave -1) |
| `PRECIO_ATIPICO` (mas de 5 veces el precio de lista) | Advertencia | Se carga y se registra |
| `ESTADO_DESCONOCIDO` | Advertencia | Se carga y se registra |

**Limitacion conocida:** una linea rechazada por `FECHA_FUTURA` no se vuelve a evaluar cuando llega su fecha, porque
la carga incremental solo relee lo que cambio en el origen. Si necesitas que entre, corrigela en el origen (eso
actualiza `updated_at`) o ejecuta `make etl-total`, que reevalua todo.

Los precios en dolares se convierten a soles con `etl.tipo-cambio-usd`. Los estados con variantes de escritura
(`E`, `ENT`, `Entregado`) se normalizan a `ENTREGADO`.

```bash
make etl                # ejecuta el ETL ahora
make etl-historial      # ultimas ejecuciones
make etl-qa             # errores inyectados por el generador vs detectados por el ETL
make etl-total          # reconstruye el DWH desde cero
```

Metricas en `/actuator/prometheus`: `etl_ejecuciones_total`, `etl_filas_extraidas_total`,
`etl_filas_cargadas_total`, `etl_excepciones_total{regla,severidad}`, `etl_duracion_seconds{fase}` y
`etl_ultima_ejecucion_exitosa_timestamp`.

---
[Volver al README](../README.md)
