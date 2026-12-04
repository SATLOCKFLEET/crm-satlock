# Cambios de esquema — CRM Satlock Fleet

Supabase: `ewyagbwgzspnphawycye`

Esta carpeta guarda los cambios de estructura de la base. No se ejecuta
automáticamente: cada archivo se corrió a mano en el SQL Editor de Supabase.
Está aquí para dejar constancia de **qué se cambió, cuándo y por qué**.

## Convención

Un archivo por cambio, nombrado `AAAA-MM-DD_NN_descripcion.sql`, en orden de
ejecución. No se edita un archivo ya ejecutado: si algo hay que corregir, se
agrega uno nuevo. Todos están escritos para poder re-ejecutarse sin romper nada
(`if not exists`, `drop constraint if exists`), por si hay que montar la base
desde cero o replicarla en un ambiente de pruebas.

## Advertencia importante

**El esquema base no está aquí.** Las tablas se crearon desde la interfaz de
Supabase antes de que existiera esta carpeta, así que lo que sigue son solo los
cambios de diciembre de 2026 en adelante. Para ver el estado real en cualquier
momento, corre `000_inspeccion_esquema.sql`.

El plan de Supabase es Free: **no hay respaldos ni recuperación a un punto en el
tiempo**. Antes de correr cualquier cosa que borre o altere datos, exporta desde
el CRM (Facturación → Estado tiene el botón de respaldo a Excel).

## Índice

| Archivo | Fecha | Qué hace |
|---|---|---|
| `000_inspeccion_esquema.sql` | — | No modifica nada. Lista columnas y restricciones de las tablas de facturación. Úsalo antes de cualquier cambio. |
| `2026-12-04_01_suspensiones_facturacion.sql` | 2026-12-04 | Pausa y cancelación de facturación recurrente: estados nuevos y tabla `facturacion_suspensiones`. |
| `2026-12-04_02_post_permanencia.sql` | 2026-12-04 | Marca de permanencia cumplida en las órdenes de comodato. |

## Tablas principales de facturación

- `solicitudes_facturacion` — la solicitud comercial. Clave de negocio:
  `consecutivo` (texto, único), que entrega la RPC `get_next_consecutivo_facturacion`.
- `solicitudes_facturacion_detalle` — los ítems de cada solicitud, con su
  modalidad (Venta Única / Recurrente / Comodato), frecuencia y plazo.
- `ordenes_programadas` — el calendario de facturación. Una fila por **fecha**,
  con todos los ítems de esa fecha dentro de `items_detalle` (jsonb). La llave
  `solicitud_id` apunta a `solicitudes_facturacion(consecutivo)` y **no tiene
  CASCADE**: Postgres bloquea el borrado de una solicitud mientras le queden
  órdenes.
- `traslados_bodega` — traslados de inventario de los comodatos, para Contabilidad.
- `facturacion_suspensiones` — bitácora y cola de autorización de pausas y
  cancelaciones.

## Cosas del modelo que conviene saber

- **Una recurrencia no vence.** El CRM mantiene una ventana móvil de 36 meses de
  órdenes sembradas y la rellena desde Facturación → Vigencia. Una recurrencia
  solo termina si alguien la pausa o la cancela.
- **El plazo del comodato (12/24/36) no es un vencimiento**, es una cláusula de
  permanencia. Cumplida, se sigue facturando al 100% y la orden queda marcada
  con `post_permanencia = true`.
- **`ordenes_programadas.total` es una columna generada** (`GENERATED ALWAYS AS`).
  Nunca se incluye en un `insert`.
- **La facturación no tiene bitácora propia.** La tabla `trazabilidad` solo audita
  oportunidades. Los consecutivos son secuenciales, así que un hueco en la serie
  delata un borrado o un número quemado.
