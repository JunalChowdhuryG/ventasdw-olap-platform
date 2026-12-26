# 0006. Cache en Redis versionada por la ultima carga del ETL

**Estado:** aceptada

## Contexto
Las consultas OLAP se repiten, y los datos solo cambian cuando corre el ETL. Hay que cachear sin servir datos obsoletos y sin acoplar el ETL a Redis.

## Decision
La clave de cache incluye el **identificador de la ultima ejecucion exitosa del ETL** (se lee de `etl.ejecucion`, con una vigencia de 5 segundos). Cuando entra una carga nueva, las claves viejas dejan de usarse solas y caducan por TTL (10 minutos).
Si Redis falla, la API responde sin cache.

## Alternativas consideradas
- **Invalidar desde el ETL tras cada carga:** obliga a que el ETL conozca Redis y a manejar fallos parciales.
- **TTL corto sin version:** puede servir datos viejos varios minutos tras una carga.

## Consecuencias
- El ETL y la API quedan desacoplados; la unica señal compartida es una tabla del DWH.
- Hay un retraso maximo de unos 5 segundos entre una carga y el uso de la cache nueva.
- `?sql=true` salta la cache para depurar.
