# Observabilidad: dashboards y alertas

Grafana (http://localhost:3000, usuario `admin`) arranca con la carpeta **VentasDW** ya cargada; el dashboard de
inicio es *Ventas*. Los dashboards estan en `infra/grafana/dashboards` y se aprovisionan como codigo.

| Dashboard | Que muestra | Fuente |
|---|---|---|
| **Ventas** | Ventas, unidades, pedidos y ticket promedio; ventas mensuales por canal; por categoria, departamento y canal; top de productos; ventas diarias. Filtro por canal y por fechas | DWH |
| **ETL: salud de la carga** | Antigüedad de la ultima ejecucion exitosa, fallidas, historial, filas y duracion por ejecucion, duracion por fase, watermarks y CSV cargados | Prometheus y DWH |
| **Calidad de datos** | Excepciones por regla, severidad y dia; tasa de rechazo; ultimas excepciones; hechos con referencias Desconocidas | DWH |
| **API OLAP: rendimiento** | Latencia p50 y p95 por operacion, trafico, agregados contra hechos, aciertos de cache, HTTP, memoria y conexiones | Prometheus |

Grafana lee el DWH con el usuario de solo lectura `u_api`. Para que los paneles de Prometheus tengan datos, los tres
servicios deben estar arriba (o cambia `infra/prometheus/prometheus.yml` si los corres desde Maven).

**Alertas** (`infra/prometheus/rules/ventasdw.yml`; se ven en http://localhost:9090/alerts y en Grafana > Alerting):

| Alerta | Condicion | Severidad |
|---|---|---|
| `EtlSinEjecucionExitosa` | Mas de 24 horas sin una ejecucion exitosa del ETL | Critica |
| `EtlEjecucionFallida` | Una ejecucion fallida en la ultima hora | Advertencia |
| `EtlTasaDeRechazoAlta` | Mas del 5 % de las lineas extraidas se rechazan (24 horas) | Advertencia |
| `ApiOlapLatenciaAlta` | p95 de una operacion OLAP sobre 1 segundo durante 5 minutos | Advertencia |
| `ApiOlapErrores5xx` | Mas del 5 % de respuestas 5xx durante 5 minutos | Advertencia |
| `ServicioCaido` | Prometheus no puede leer un servicio durante 2 minutos | Critica |

Solo se evaluan y se muestran: para recibir correos o mensajes de Slack haria falta agregar un Alertmanager.
Las reglas y las consultas PromQL clave de los dashboards tienen pruebas con `promtool`
(`make alertas-test`, que tambien corre en GitHub Actions).

**Provocar una falla para ver la alerta:**

```bash
docker compose stop postgres-oltp      # el ETL no podra extraer
make etl                               # responde 500 y queda una ejecucion FALLIDA
# En ~1 minuto: el dashboard <<ETL: salud de la carga>> muestra la ejecucion fallida
# y la alerta EtlEjecucionFallida pasa a Firing en http://localhost:9090/alerts
docker compose start postgres-oltp && make etl     # se recupera sola: carga incremental normal
```

---
[Volver al README](../README.md)
