# 0008. Observabilidad como codigo: dashboards, alertas con pruebas y contadores en cero

**Estado:** aceptada

## Contexto
Los dashboards y las alertas deben poder reproducirse con `docker compose up`, revisarse en un pull request y probarse.

## Decision
- **Dashboards de Grafana aprovisionados como JSON** en el repositorio (ventas, ETL, calidad, API), con identificadores de origen de datos fijos.
- **Alertas como reglas de Prometheus**, con pruebas unitarias de `promtool` que tambien corren en la integracion continua. No se incluye Alertmanager: las reglas se evaluan y se muestran en Prometheus y Grafana.
- Las consultas de los dashboards se validaron ejecutandolas contra una base real; las de PromQL, con series de ejemplo.
- Los **contadores se registran en cero al arrancar**: Prometheus no cuenta el salto de "no existe" a 1, y sin esto la primera falla del ETL no habria disparado la alerta.
- El indicador de "ultima ejecucion exitosa" parte de lo guardado en la base tras un reinicio.

## Alternativas consideradas
- **Alertas en Grafana:** mas integradas con la interfaz, pero mas dificiles de probar fuera de Grafana.
- **Dashboards creados a mano en la interfaz:** no se pueden revisar ni reproducir.

## Consecuencias
- Cualquiera puede levantar el proyecto y ver lo mismo.
- Para recibir notificaciones habria que añadir un Alertmanager (queda como extension).
- Un error de macros de Grafana (`$__timeFilter` solo admite una columna simple) se descubrio al usarlo: ahora hay una regla de revision.
