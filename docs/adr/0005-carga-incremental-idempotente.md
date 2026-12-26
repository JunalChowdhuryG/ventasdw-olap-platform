# 0005. Carga incremental por `updated_at`, con solape e idempotencia

**Estado:** aceptada

## Contexto
Recargar todo cada vez no escala. Hace falta detectar que cambio en el origen, tolerar transacciones que se confirman tarde y poder repetir una carga sin dañar nada.

## Decision
- Cada tabla del OLTP tiene `updated_at`, mantenido por triggers (un cambio en una linea tambien actualiza su pedido).
- Cada ejecucion lee desde el **watermark menos 5 minutos de solape** hasta el instante actual del origen.
- Las cargas son **idempotentes**: upsert por clave natural, y solo se actualiza una fila si algun valor cambio.
- El watermark avanza **solo si toda la transaccion de carga termina bien**.
- Un pedido que pasa a cancelado o devuelto se **elimina** del DWH.
- Los CSV del canal online se procesan una sola vez (se registran por nombre).

## Alternativas consideradas
- **CDC con Debezium y Kafka:** casi en tiempo real; es la extension natural, pero añade varias piezas.
- **Comparar tablas completas o usar solo triggers de auditoria:** mas costosos o mas invasivos.

## Consecuencias
- Repetir una carga no cambia nada (hay pruebas que lo comprueban).
- Limitacion conocida: una linea rechazada por fecha futura no se reevalua sola cuando llega su fecha; se corrige en el origen o con una carga total.
- El generador usa `updated_at` real en el flujo diario para que el incremental vea tambien los pedidos de fechas pasadas que llegan tarde.
