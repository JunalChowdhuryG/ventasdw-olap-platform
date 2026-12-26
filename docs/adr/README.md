# Registro de decisiones de arquitectura (ADR)

Cada decision importante del proyecto queda escrita con su contexto, las alternativas que se consideraron y sus consecuencias.

| # | Decision | Estado |
|---|---|---|
| [0001](0001-postgresql-como-dwh.md) | PostgreSQL como motor del Data Warehouse | Aceptada |
| [0002](0002-sql-en-vez-de-mdx.md) | Consultas OLAP en SQL (ROLLUP, CUBE) en vez de MDX | Aceptada |
| [0003](0003-etl-en-sql-por-conjuntos.md) | ETL en SQL por conjuntos, sin Spring Batch | Aceptada |
| [0004](0004-scd2-y-claves-sustitutas.md) | SCD tipo 2 con claves sustitutas y restriccion de no solapamiento | Aceptada |
| [0005](0005-carga-incremental-idempotente.md) | Carga incremental por `updated_at`, con solape e idempotencia | Aceptada |
| [0006](0006-cache-versionada-por-etl.md) | Cache en Redis versionada por la ultima carga del ETL | Aceptada |
| [0007](0007-motor-olap-con-jdbc-y-lista-blanca.md) | Motor OLAP con JDBC puro y lista blanca del cubo | Aceptada |
| [0008](0008-observabilidad-como-codigo.md) | Observabilidad como codigo: dashboards, alertas con pruebas y contadores en cero | Aceptada |
| [0009](0009-calidad-con-errores-inyectados.md) | Calidad de datos verificada con errores inyectados | Aceptada |

Formato: contexto, decision, alternativas y consecuencias.
