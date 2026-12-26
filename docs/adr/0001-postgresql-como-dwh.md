# 0001. PostgreSQL como motor del Data Warehouse

**Estado:** aceptada

## Contexto
El proyecto necesita un DWH con esquema estrella, agregaciones con subtotales y particionado, sobre un volumen de unos 300 mil hechos que puede crecer a millones.

## Decision
Usar **PostgreSQL 16**, en una instancia separada del OLTP.

## Alternativas consideradas
- **ClickHouse o DuckDB:** mas rapidos en analitica a gran escala, pero añaden un motor que operar y un SQL con diferencias. Para este volumen no se justifica.
- **Un solo PostgreSQL para OLTP y DWH:** mas simple, pero mezcla cargas transaccionales con analiticas y no deja ver la separacion entre ambos mundos.

## Consecuencias
- `ROLLUP`, `CUBE`, `FILTER`, particionado por rango, vistas materializadas y restricciones de exclusion vienen incluidos.
- Si el volumen crece mucho, la capa de consulta es portable: se puede comparar contra un motor columnar sin tocar el modelo.
- Los respaldos y el despliegue usan las mismas herramientas que el resto del proyecto.
