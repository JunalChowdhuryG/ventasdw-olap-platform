# 0007. Motor OLAP con JDBC puro y lista blanca del cubo

**Estado:** aceptada

## Contexto
La API genera SQL dinamico a partir de solicitudes JSON. Eso es un riesgo de inyeccion y se quiere un motor facil de probar.

## Decision
- El motor (`olap-api/.../core`) usa **JDBC estandar y no depende de Spring**: se prueba contra PostgreSQL con JUnit sin levantar la aplicacion.
- **Ningun identificador SQL viene de la solicitud**: tablas, columnas y expresiones salen de los metadatos del cubo (lista blanca). Los valores de los filtros viajan siempre como parametros.
- La respuesta JSON se arma con un serializador minimo, lo que permite guardarla tal cual en Redis y devolverla sin reprocesar.
- Se usan agregados materializados cuando el resultado es identico al de la tabla de hechos, y las pruebas lo comprueban.

## Alternativas consideradas
- **Query builders o JPA/Criteria:** poco adecuados para agrupaciones OLAP dinamicas con `ROLLUP`.
- **Jackson para toda la salida:** funciona, pero obliga a deserializar al leer de la cache.

## Consecuencias
- 40 pruebas del motor corren contra una base real, con totales verificables a mano.
- Añadir una dimension o medida es agregar una entrada a los metadatos.
- El serializador propio hay que mantenerlo (es pequeño y tiene pruebas).
