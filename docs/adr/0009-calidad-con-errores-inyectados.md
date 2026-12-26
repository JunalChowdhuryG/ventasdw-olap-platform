# 0009. Calidad de datos verificada con errores inyectados

**Estado:** aceptada

## Contexto
Las reglas de calidad de un ETL suelen "probarse" mirando que no falle. Se quiere demostrar que **detectan lo que deben**.

## Decision
- El generador de datos **inyecta errores a proposito** (1 % de las lineas, siete tipos) y los registra en una "hoja de respuestas" (`qa_error_inyectado`).
- El ETL registra cada excepcion con su regla y severidad (`etl.excepcion`).
- Un comparador cruza ambas tablas (`make etl-qa`): en cada regla, lo inyectado debe ser igual a lo detectado.
- Las reglas distinguen entre **rechazar** (error), **corregir** (imputar o usar el miembro Desconocido) y **advertir**. Los pedidos cancelados no son un error: se excluyen.
- La regla de precio atipico compara contra el precio de lista (mas de 5 veces), no contra la dispersion de la categoria.

## Alternativas consideradas
- **Desviacion estandar por categoria:** marcaba compras grandes legitimas como atipicas y es inestable en lotes pequeños.
- **Solo pruebas unitarias con datos minimos:** tambien existen (cada regla se dispara una vez), pero no prueban el comportamiento con 300 mil lineas.

## Consecuencias
- Hay una verificacion de extremo a extremo reproducible de la calidad.
- El generador y el ETL quedan acoplados por diseño (la hoja de respuestas vive en el OLTP, que solo existe en desarrollo).
