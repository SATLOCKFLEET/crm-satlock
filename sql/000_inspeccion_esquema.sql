-- ═══════════════════════════════════════════════════════════════════════
-- 000 · INSPECCIÓN DE ESQUEMA — no modifica nada
-- ═══════════════════════════════════════════════════════════════════════
-- Para qué sirve: antes de agregar un estado nuevo, una columna o una tabla,
-- esto te dice qué hay realmente. Es especialmente importante por los CHECK:
-- varias columnas `estado` tienen una lista cerrada de valores permitidos, y
-- si intentas guardar uno que no está en la lista, Postgres lo rechaza. En el
-- CRM eso se ve como una acción que "no hace nada" sin mensaje de error.
--
-- Cómo se usa: pégalo en el SQL Editor de Supabase y córrelo. Devuelve dos
-- bloques en una sola tabla, marcados en la columna `tipo`:
--   columna     → cada campo y su tipo de dato
--   restriccion → llaves, únicos y CHECK, con su definición completa
--
-- Para mirar otras tablas, agrégalas a las dos listas `in (...)` de abajo.
-- ═══════════════════════════════════════════════════════════════════════

select 'columna' as tipo,
       table_name  as objeto,
       column_name as detalle,
       data_type   as definicion
from information_schema.columns
where table_schema = 'public'
  and table_name in (
    'solicitudes_facturacion',
    'solicitudes_facturacion_detalle',
    'ordenes_programadas',
    'facturacion_suspensiones',
    'traslados_bodega'
  )

union all

select 'restriccion',
       rel.relname,
       con.conname,
       pg_get_constraintdef(con.oid)
from pg_constraint con
join pg_class     rel on rel.oid = con.conrelid
join pg_namespace nsp on nsp.oid = rel.relnamespace
where nsp.nspname = 'public'
  and rel.relname in (
    'solicitudes_facturacion',
    'solicitudes_facturacion_detalle',
    'ordenes_programadas',
    'facturacion_suspensiones',
    'traslados_bodega'
  )

order by 1, 2, 3;
