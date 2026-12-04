-- ═══════════════════════════════════════════════════════════════════════
-- 2026-12-04 · 02 — Marca de permanencia cumplida
-- ═══════════════════════════════════════════════════════════════════════
-- Ejecutado en Supabase el 4 de diciembre de 2026. Resultado: Success.
--
-- POR QUÉ
-- `generarOrdenes` cortaba la facturación del comodato exactamente en su
-- plazo: un comodato a 12 meses generaba 12 órdenes y se acababa. El mes 13
-- simplemente no existía — sin error y sin aviso, se dejaría de facturar un
-- servicio activo.
--
-- El plazo de 12, 24 o 36 meses no es un vencimiento del servicio: es la
-- cláusula de permanencia que se negocia con el cliente. Cumplida, se sigue
-- facturando con normalidad y al 100% del valor. Lo que cambia es la
-- situación comercial: el cliente ya puede cancelar sin penalidad, así que
-- es el momento de activar una renovación tecnológica.
--
-- QUÉ HACE
-- Agrega la marca a nivel de orden. El CRM la pone cuando la cuota del
-- contrato (contada desde `cuota_inicial`, no desde la primera orden) supera
-- el plazo negociado. Con ella, la Agenda pinta la orden distinto y la
-- pestaña Vigencia puede listar los negocios fuera de permanencia.
--
-- EL ÍNDICE ES PARCIAL
-- Solo indexa las filas en true, que son las pocas que se consultan. Un
-- índice completo sobre un booleano con mayoría de false no sirve de nada y
-- ocupa espacio.
--
-- SOBRE LAS FILAS QUE YA EXISTÍAN
-- Quedan en false por el DEFAULT. Es correcto para las cuotas dentro de
-- permanencia, que es lo único que había: el código viejo nunca generó
-- órdenes más allá del plazo. Las que se siembren desde Vigencia sí salen
-- marcadas como corresponde.
--
-- PARA DESHACERLO
--   alter table public.ordenes_programadas drop column post_permanencia;
-- (el índice se va solo con la columna)
-- ═══════════════════════════════════════════════════════════════════════

alter table public.ordenes_programadas
  add column if not exists post_permanencia boolean not null default false;

create index if not exists idx_ordenes_post_permanencia
  on public.ordenes_programadas (post_permanencia)
  where post_permanencia = true;

comment on column public.ordenes_programadas.post_permanencia is
  'true = la cuota cae después del plazo de permanencia negociado del comodato. Se factura igual, al 100%, pero el negocio ya cumplió su cláusula: el cliente puede cancelar o toca activar renovación tecnológica.';
