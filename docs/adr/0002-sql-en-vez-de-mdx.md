# 0002. Consultas OLAP en SQL (ROLLUP, CUBE) en vez de MDX

**Estado:** aceptada

## Contexto
El curso presenta MDX y los cubos multidimensionales. Hace falta exponer drill-down, drill-up, drill-across, roll-across, pivot y page.

## Decision
Modelar el cubo en una capa de metadatos (dimensiones, jerarquias, medidas) y **traducir cada operacion a SQL estandar de PostgreSQL**. El pivot se arma en Java a partir de una consulta agrupada.

## Alternativas consideradas
- **Servidor OLAP dedicado con MDX (Mondrian, SSAS):** mas fiel al curso, pero exige otra pieza de infraestructura y otro lenguaje que casi no se usa en equipos de ingenieria de datos modernos.

## Consecuencias
- Menos infraestructura y SQL portable.
- Los conceptos del cubo (jerarquias, medidas aditivas y no aditivas, agregados) se conservan en la API.
- No hay un lenguaje de consulta propio: las consultas se expresan como un contexto JSON.
