# 0004. SCD tipo 2 con claves sustitutas y restriccion de no solapamiento

**Estado:** aceptada

## Contexto
Un producto puede cambiar de categoria y un cliente de correo o nombre. Los reportes historicos deben conservar los valores de su epoca, y la clave del sistema de origen no basta para distinguir versiones.

## Decision
- Dimensiones **producto y cliente con SCD tipo 2**: una fila por version, con `vigente_desde`, `vigente_hasta` (intervalo semiabierto) y `es_actual`.
- **Claves sustitutas** generadas por el DWH en todas las dimensiones; la clave natural se conserva aparte.
- Una **restriccion de exclusion** (`EXCLUDE USING gist`) impide que dos versiones del mismo producto o cliente esten vigentes a la vez.
- Al cargar un hecho se busca la version **vigente en la fecha de la venta**.
- Geografia y empleado usan SCD tipo 1 (se sobrescriben). `precio_lista` se trata como SCD tipo 1 dentro de producto.
- Un segundo cambio el mismo dia corrige la version actual en vez de crear otra.

## Alternativas consideradas
- **Solo SCD tipo 1:** mas simple, pero reescribe el pasado.
- **Tabla de historial separada:** complica cada consulta.

## Consecuencias
- Las consultas de ventas por categoria respetan la categoria de cada epoca.
- La base garantiza la integridad de las versiones, no solo el codigo.
- La carga total recalcula una sola version por entidad (la historia de cambios se pierde): es lo esperable al reconstruir desde el origen.
