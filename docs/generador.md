# Generador de datos (`oltp-generator`)

Al arrancar con el OLTP vacio carga **dos años de ventas** (unos 125 mil pedidos y 290 mil lineas en
unos 30 segundos). Cada dia genera tres cosas:

- **Canal tienda:** pedidos y lineas en el OLTP (PostgreSQL).
- **Canal online:** un archivo CSV por dia en `generador.directorio-csv` (en Docker, el volumen `csv-data`,
  que el ETL monta en solo lectura). Los precios vienen en USD (85 %) o PEN, y los `pedido_online_id`
  pueden coincidir con ids del OLTP a proposito: la clave de la tabla de hechos incluye el canal.
- **Flujo diario:** pedidos nuevos, avance de estados (PENDIENTE a ENTREGADO, con variantes de codificacion
  como `E`, `ENT` o `Entregado`) y cambios en maestros (un producto cambia de categoria, clientes cambian de
  correo, nombre o ciudad). Esos cambios son los que el ETL debe versionar con SCD tipo 2.

El modelo tiene estacionalidad (diciembre, Fiestas Patrias, fin de semana), popularidad desigual de productos y
clientes, y descuentos discretos. Con la misma semilla produce los mismos datos del historico.

**Errores inyectados a proposito** (1 % de las lineas, `generador.tasa-errores`), para ejercitar las reglas de
calidad del ETL. Cada uno queda registrado en `qa_error_inyectado` (OLTP), de modo que se puede comparar con
`etl.excepcion`:

| Tipo | Donde | Que debe hacer el ETL |
|---|---|---|
| `PRECIO_NULO` | OLTP y CSV | Imputar con `precio_lista` y registrar <<corregido>> |
| `CANTIDAD_NO_POSITIVA` | OLTP y CSV | Rechazar y registrar |
| `PRECIO_ATIPICO` (50 a 100 veces el normal) | OLTP y CSV | Cargar y registrar advertencia |
| `PRODUCTO_NULO` | OLTP | Usar el miembro Desconocido y registrar |
| `PRODUCTO_INEXISTENTE` | CSV | Usar el miembro Desconocido y registrar |
| `FECHA_FUTURA` | OLTP y CSV | Rechazar y registrar |
| `LINEA_DUPLICADA` | CSV | Conservar una sola |

Controles utiles:

```bash
make generar-dia                        # fuerza el flujo de hoy (cambios en maestros, estados y pedidos)
make generar-dia FECHA=2026-10-03       # o el de una fecha concreta
```

Parametros (en `application.yml` o variables de entorno `GENERADOR_*`, escribiendo el nombre sin guiones: `GENERADOR_PEDIDOSPORDIA`): semilla, años de historico,
pedidos por dia, clientes, tasa de errores, proporcion online y cron del flujo diario (1:00, hora de Lima).
Para una prueba rapida: `GENERADOR_ANOSHISTORICO=1`.

Formato del CSV (`ventas_online_AAAAMMDD.csv`, UTF-8, coma como separador, celda vacia = nulo):

```
pedido_online_id,linea,fecha_pedido,estado,cliente_id,razon_social,email,ciudad_id,producto_id,
descripcion,categoria,cantidad,precio_unitario,descuento,moneda,updated_at
```

---
[Volver al README](../README.md)
