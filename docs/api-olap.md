# API OLAP (`olap-api`)

Sirve el cubo de ventas sobre el esquema estrella, con las seis operaciones OLAP del curso. El servidor no guarda
estado: cada operacion recibe un **contexto** (que atributos van en filas y columnas, que medidas, que filtros) y
devuelve el contexto resultante junto con los datos y las operaciones que siguen disponibles.

| Operacion | Endpoint | Efecto |
|---|---|---|
| Consulta | `POST /api/v1/olap/consulta` | Agrega medidas por los atributos elegidos, con filtros, orden, limite y subtotales |
| Drill-down | `POST /api/v1/olap/drill-down` | Baja un nivel en la jerarquia de una dimension (año a trimestre); acepta un miembro para ver su detalle |
| Drill-up | `POST /api/v1/olap/drill-up` | Sube un nivel |
| Drill-across | `POST /api/v1/olap/drill-across` | Agrega un criterio de analisis (por ejemplo, desglosar por canal) |
| Roll-across | `POST /api/v1/olap/roll-across` | Quita un criterio y vuelve a agregar |
| Pivot | `POST /api/v1/olap/pivot` | Mueve atributos entre filas y columnas; la respuesta trae la tabla dinamica |
| Page | `POST /api/v1/olap/page` | Divide el cubo por los valores de un atributo, como paginas de un libro |
| Metadatos | `GET /api/v1/olap/metadatos` | Dimensiones, jerarquias, atributos, medidas y agregados |
| Valores | `GET /api/v1/olap/metadatos/valores?atributo=...&q=...` | Valores distintos de un atributo, para armar filtros |

Ejemplos de todas las operaciones en [`requests/olap.http`](../requests/olap.http) (VS Code con REST Client o IntelliJ).
Un atajo: `make olap-ejemplo`.

```bash
curl -s -X POST localhost:8080/api/v1/olap/consulta -H 'Content-Type: application/json' \
  -d '{"filas":["fecha.anio","producto.categoria"],"medidas":["ventas","unidades"]}'
```

- **Cubo:** seis dimensiones (fecha, producto, cliente, geografia, empleado y canal) con jerarquias (año, trimestre,
  mes, dia; categoria y producto; pais, departamento, provincia y ciudad; cargo y empleado) y siete medidas
  (ventas, unidades, pedidos, lineas, ticket promedio, precio promedio y descuento promedio). Un atributo se escribe
  `dimension.nivel`, por ejemplo `fecha.anio`.
- **Agregados materializados:** si la consulta lo permite (medidas aditivas y atributos cubiertos), se responde desde
  una vista materializada; el campo `origen` de la respuesta lo indica. El resultado es identico al de la tabla de
  hechos (hay pruebas que lo comprueban). `"usarAgregados": false` lo desactiva.
- **Cache en Redis:** la clave incluye la ultima carga exitosa del ETL, asi que al entrar datos nuevos las respuestas
  viejas dejan de usarse solas. El encabezado `X-Cache` dice `HIT`, `MISS` o `BYPASS`. Si Redis falla, la API sigue
  sin cache. `?sql=true` devuelve ademas el SQL generado y se salta la cache.
- **Seguridad:** ningun identificador SQL viene de la solicitud (todo sale de una lista blanca del cubo) y los valores
  de los filtros viajan como parametros. La API se conecta con un usuario de solo lectura (`u_api`).
- **Errores:** una solicitud invalida responde `400` con `{"error": "..."}`.
- **Metricas:** `olap_consultas_total{operacion}`, `olap_consulta_duracion_seconds{operacion,origen}`,
  `olap_cache_aciertos_total` y `olap_cache_fallos_total`.

Latencia medida sobre 273 mil hechos (sin cache, equipo de pruebas): de 26 a 190 ms en consultas por agregados,
y hasta 480 ms en la peor (ventas y pedidos distintos por cada uno de los 730 dias); todas con p95 por debajo de 500 ms.

---
[Volver al README](../README.md)
