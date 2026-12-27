# **Ventas Data Warehouse**

**Plataforma de Data Warehouse y analisis OLAP para ventas**: un OLTP simulado, un ETL incremental con historia de cambios (SCD tipo 2) y reglas de calidad, un esquema estrella en PostgreSQL y una API con las operaciones OLAP clasicas (drill-down, drill-up, drill-across, roll-across, pivot y page), con cache, metricas, dashboards y alertas.

![CI](https://github.com/JunalChowdhuryG/ventasdw-olap-platform/actions/workflows/ci.yml/badge.svg)
![Java](https://img.shields.io/badge/Java-21-blue)
![Spring Boot](https://img.shields.io/badge/Spring%20Boot-4.1-brightgreen)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-blue)
![License](https://img.shields.io/badge/license-MIT-green)

## Que demuestra este proyecto

- **Modelado dimensional:** esquema estrella con dimensiones jerarquicas, granularidad a nivel de linea de pedido, medidas aditivas y no aditivas, particionado por año y agregados materializados.
- **ETL robusto:** carga inicial, incremental y total; idempotente; en una sola transaccion; con watermark, solape y control de archivos procesados.
- **Historia de cambios (SCD tipo 2):** claves sustitutas y una restriccion en la base que impide versiones solapadas; las ventas antiguas conservan los valores de su epoca.
- **Calidad de datos comprobable:** 14 reglas (rechazar, corregir, advertir) y una prueba que compara los errores inyectados a proposito con los detectados.
- **API OLAP segura:** el SQL se genera desde una lista blanca del cubo, los valores van como parametros y las respuestas se cachean en Redis de forma que los datos nuevos invalidan la cache solos.
- **Observabilidad como codigo:** 4 dashboards de Grafana, 6 alertas de Prometheus con pruebas de `promtool`, y metricas de negocio y de sistema.
- **Operacion:** todo se levanta con Docker Compose, hay respaldo y restauracion del DWH, CI en GitHub Actions y una prueba de humo de extremo a extremo.

Medido en un entorno de pruebas con 2 años de ventas (unas 290 mil lineas): carga inicial en unos 35 segundos, cargas incrementales en fracciones de segundo y consultas OLAP tipicas con p95 por debajo de 500 ms.

## Arquitectura

Las capas replican las de un Data Warehouse clasico: fuentes (OLTP), Load Manager (ETL), DW Manager, Query Manager y herramientas de analisis.

```mermaid
flowchart LR
  subgraph OLTP["OLTP - Fuentes"]
    GEN["Generador de ventas<br/>Spring Boot"]
    PGO[("PostgreSQL OLTP")]
    CSV["Archivos CSV<br/>canal online"]
    GEN --> PGO
  end
  subgraph ETL["Load Manager - ETL"]
    EXT["Extraccion"]
    STG[("Staging")]
    TRF["Transformacion y limpieza"]
    LOAD["Carga"]
    EXC[("etl.excepcion")]
    EXT --> STG --> TRF --> LOAD
    TRF -.->|rechazados| EXC
  end
  subgraph DWM["DW Manager"]
    DWH[("PostgreSQL DWH<br/>esquema estrella")]
    CTL[("Metadatos ETL")]
  end
  subgraph QM["Query Manager"]
    API["API OLAP<br/>Spring Boot"]
    RED[("Redis<br/>cache")]
    API <--> RED
  end
  subgraph OBS["Observabilidad"]
    PROM["Prometheus"]
    GRAF["Grafana"]
    PROM --> GRAF
  end
  PGO --> EXT
  CSV --> EXT
  LOAD --> DWH
  LOAD --> CTL
  DWH --> API
  API --> USR["Usuarios y clientes HTTP"]
  ETL -.->|metricas| PROM
  API -.->|metricas| PROM
  DWH --> GRAF
```

| Capa | Componente | Modulo o servicio |
|---|---|---|
| OLTP | PostgreSQL transaccional + generador de ventas (tienda) y CSV (online) | `oltp-generator` |
| Load Manager (ETL) | Extraccion, staging, calidad, SCD2 y carga | `etl-service` |
| DW Manager | PostgreSQL con esquema estrella, particiones y agregados | `postgres-dwh` (migraciones en `etl-service`) |
| Query Manager | Operaciones OLAP, agregados y cache | `olap-api` |
| Observabilidad | Metricas, dashboards y alertas | Prometheus y Grafana |

### Modelo dimensional

```mermaid
erDiagram
  FACT_VENTAS }o--|| DIM_FECHA : fecha_key
  FACT_VENTAS }o--|| DIM_PRODUCTO : producto_key
  FACT_VENTAS }o--|| DIM_CLIENTE : cliente_key
  FACT_VENTAS }o--|| DIM_GEOGRAFIA : geografia_key
  FACT_VENTAS }o--|| DIM_EMPLEADO : empleado_key
  FACT_VENTAS }o--|| DIM_CANAL : canal_key
  FACT_VENTAS {
    int fecha_key FK
    int producto_key FK
    int cliente_key FK
    int geografia_key FK
    int empleado_key FK
    int canal_key FK
    int pedido_id "dimension degenerada"
    int linea "dimension degenerada"
    int cantidad
    decimal precio_unitario
    decimal descuento
    decimal importe_total
  }
  DIM_FECHA {
    int fecha_key PK
    date fecha
    int anio
    int trimestre
    int mes
    string nombre_mes
    int dia
    string dia_semana
  }
  DIM_PRODUCTO {
    int producto_key PK
    int producto_id "clave natural"
    string producto
    string categoria
    decimal precio_lista
    date vigente_desde
    date vigente_hasta
    boolean es_actual
  }
  DIM_CLIENTE {
    int cliente_key PK
    int cliente_id "clave natural"
    string cliente
    string email
    date vigente_desde
    date vigente_hasta
    boolean es_actual
  }
  DIM_GEOGRAFIA {
    int geografia_key PK
    string pais
    string departamento
    string provincia
    string ciudad
  }
  DIM_EMPLEADO {
    int empleado_key PK
    int empleado_id "clave natural"
    string empleado
    string cargo
  }
  DIM_CANAL {
    int canal_key PK
    string canal
  }
```

### Flujo del ETL

```mermaid
flowchart TD
  S(["Inicio del job ETL"]) --> W["Leer watermark en etl.control"]
  W --> Q{"¿Existe watermark?"}
  Q -->|No| IL["Carga inicial: extraccion completa"]
  Q -->|Si| INC["Carga incremental: updated_at mayor al watermark"]
  IL --> STG["Volcar a tablas de staging"]
  INC --> STG
  STG --> TR["Transformar: codificacion, unidades,<br/>nombres y fuentes multiples"]
  TR --> DQ{"¿Pasa las reglas de calidad?"}
  DQ -->|No| EX["Registrar en etl.excepcion"]
  DQ -->|Si| DM["Cargar dimensiones<br/>SCD2 y upsert"]
  DM --> FT["Cargar fact_ventas<br/>con claves sustitutas"]
  FT --> UPD["Actualizar watermark y metricas"]
  EX -.-> UPD
  UPD --> INV["Invalidar cache de Redis"]
  INV --> E(["Fin"])
```

## Capturas

| | |
|---|---|
| ![Ventas](docs/img/17-grafana-ventas.png) **Ventas** | ![ETL](docs/img/21-grafana-etl.png) **ETL: salud de la carga** |
| ![Calidad](docs/img/20-grafana-calidad.png) **Calidad de datos** | ![API](docs/img/19-grafana-api.png) **API OLAP: rendimiento** |
| ![Errores inyectados contra detectados](docs/img/08-etl-qa.png) **Errores inyectados y detectados** | ![SCD2](docs/img/23-scd2.png) **Historia de cambios (SCD2)** |
| ![Alerta](docs/img/25-prometheus-alerta.png) **Alerta tras una falla del ETL** | ![Operaciones OLAP](docs/img/13-api-pivot.png) **Pivot en la API OLAP** |

## Inicio rapido (unos 10 minutos)

Requisitos: Docker con Docker Compose, y `make` (en Windows, Git Bash o WSL). Para compilar fuera de Docker: Java 21 y Maven 3.9.

```bash
make init            # crea .env con valores de desarrollo
make apps-up         # construye y levanta todo (la primera vez tarda unos minutos)
```

Espera a que el generador termine de cargar el historico (cerca de un minuto). **No ejecutes el ETL antes**:

```bash
docker compose logs oltp-generator | grep -i "historico cargado"
make etl             # carga inicial (unos 35 segundos)
make smoke           # prueba de humo: ETL, calidad, API y cache
```

Luego abre:

| Servicio | URL |
|---|---|
| Grafana (usuario `admin`, clave en `.env`) | http://localhost:3000 |
| Prometheus y alertas | http://localhost:9090 |
| API OLAP | http://localhost:8080/api/v1/olap/metadatos |

Para una version mas ligera: `GENERADOR_ANOSHISTORICO=1 make apps-up`.

## Comandos utiles

| Comando | Que hace |
|---|---|
| `make etl` / `make etl-total` | Ejecuta el ETL (inicial o incremental) o reconstruye el DWH desde cero |
| `make etl-historial` / `make etl-qa` | Ultimas ejecuciones / errores inyectados frente a detectados |
| `make generar-dia` | Fuerza un dia de operacion nueva (pedidos, estados y cambios en maestros) |
| `make olap-ejemplo` / `make olap-trafico` | Una consulta de ejemplo / trafico variado para el dashboard de la API |
| `make backup` / `make restore ARCHIVO=...` | Respaldo y restauracion del DWH |
| `make test` | Pruebas unitarias y de integracion (usa Docker para Testcontainers) |
| `make alertas-test` | Valida y prueba las reglas de alerta y las consultas PromQL |
| `make smoke` | Prueba de humo de extremo a extremo |
| `make reset` | Borra todos los datos y empieza de cero |

La lista completa esta en el `Makefile` (`make -n` muestra lo que hace cada uno).

## Pruebas y calidad

- Mas de 60 pruebas automatizadas: unitarias y de integracion con PostgreSQL real (Testcontainers) para el generador, el ETL, las migraciones y el motor OLAP.
- Las reglas de alerta y las consultas PromQL de los dashboards tienen pruebas con `promtool`.
- GitHub Actions compila, ejecuta las pruebas, valida el `docker-compose`, prueba las alertas y construye las imagenes; hay ademas un flujo manual de extremo a extremo.
- La prueba de humo (`scripts/smoke-test.sh`) comprueba servicios, ETL, calidad, API, cache y metricas sobre la plataforma levantada.

## Decisiones de diseño

Cada decision importante tiene su registro en [`docs/adr`](docs/adr/README.md): PostgreSQL como DWH, SQL en vez de MDX, ETL en SQL por conjuntos, SCD tipo 2, carga incremental idempotente, cache versionada por el ETL, motor OLAP con lista blanca, observabilidad como codigo y calidad verificada con errores inyectados.

## Documentacion

- [Generador de datos](docs/generador.md): historico, flujo diario, CSV del canal online y errores inyectados.
- [ETL](docs/etl.md): fases, reglas de calidad y limitaciones conocidas.
- [API OLAP](docs/api-olap.md): operaciones, contexto, agregados y cache. Ejemplos en [`requests/olap.http`](requests/olap.http).
- [Observabilidad](docs/observabilidad.md): dashboards, alertas y como provocar una falla.
- [Guia de demo](docs/guia-demo.md): paso a paso para reproducir la demo y sacar capturas.
- [Publicar en GitHub](docs/publicar-en-github.md): nombre, descripcion, etiquetas y secuencia de commits.

## Estructura

```
ventas-dw/
├── dwh-common/        enumeraciones compartidas
├── oltp-generator/    esquema del OLTP y generador de datos (tienda y CSV online)
├── etl-service/       migraciones del DWH (V1 a V8), ETL, scheduler, metricas y API de control
├── olap-api/          Query Manager: motor OLAP, cache y metricas
├── infra/             init de PostgreSQL, Prometheus (reglas y pruebas) y Grafana (dashboards)
├── db/                verificar_dwh.sql
├── scripts/           respaldo, restauracion, prueba de humo y trafico de ejemplo
├── requests/          ejemplos de la API OLAP
├── docs/              documentacion, ADR y capturas
└── docker-compose.yml
```

**Usuarios de base de datos (minimo privilegio):** `dwh` (dueño, migraciones), `u_etl` (escribe el ETL), `u_api` (solo lectura: API y Grafana), `oltp` (dueño del OLTP) y `oltp_ro` (lectura del ETL sobre el OLTP). Las claves de `.env.example` son solo para desarrollo.

## Limitaciones y proximos pasos

- Una linea rechazada por fecha futura no se reevalua sola cuando llega su fecha (se corrige en el origen o con una carga total).
- Las alertas se evaluan y se muestran, pero no se envian: faltaria un Alertmanager.
- La API no tiene autenticacion; para produccion haria falta (por ejemplo, con un servidor de identidad).
- Ideas: ingesta casi en tiempo real con Debezium y Kafka, orquestacion con Airflow, transformaciones con dbt y una comparacion de rendimiento con ClickHouse o DuckDB.

## Licencia

[MIT](LICENSE).
