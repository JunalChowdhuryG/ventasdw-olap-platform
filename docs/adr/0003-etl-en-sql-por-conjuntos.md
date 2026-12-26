# 0003. ETL en SQL por conjuntos, sin Spring Batch

**Estado:** aceptada (reemplaza la propuesta inicial de usar Spring Batch)

## Contexto
La primera propuesta era un ETL con Spring Batch. Al diseñarlo se vio que el trabajo pesado (limpiar, comparar con dimensiones, resolver claves sustitutas, aplicar SCD2) ocurre sobre datos que ya estan en la base. Ademas, Spring Batch 6 reorganizo sus paquetes y APIs, algo que no se podia comprobar sin compilar.

## Decision
Extraer a tablas de staging por lotes con JDBC y hacer **todo lo demas con SQL por conjuntos dentro del DWH**, en una sola transaccion. Un servicio Spring Boot orquesta, registra metricas y expone la API de control.

## Alternativas consideradas
- **Spring Batch** (lector, procesador y escritor por fila o por bloque): pensado para procesar fila a fila; aqui aporta poco y resulta bastante mas lento.
- **Airflow o dbt:** buenos candidatos como extension (orquestacion y transformaciones versionadas); fuera del alcance inicial.

## Consecuencias
- Unas 290 mil lineas se cargan en unos 35 segundos (carga inicial) y las cargas incrementales tardan fracciones de segundo.
- Una sola transaccion: si algo falla no cambia nada y el watermark no avanza.
- La logica vive en SQL (mas dificil de depurar paso a paso): se compensa con pruebas de integracion que disparan cada regla una vez.
