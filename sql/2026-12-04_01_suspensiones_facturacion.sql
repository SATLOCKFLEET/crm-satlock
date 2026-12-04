-- ═══════════════════════════════════════════════════════════════════════
-- 2026-12-04 · 01 — Pausa y cancelación de facturación recurrente
-- ═══════════════════════════════════════════════════════════════════════
-- Ejecutado en Supabase el 4 de diciembre de 2026. Resultado: Success.
--
-- POR QUÉ
-- Hasta aquí no había forma de parar una recurrencia. Un ítem Recurrente deja
-- 36 órdenes sembradas y un Comodato todas las de su plazo; para apagarlas
-- había que editar la solicitud —que las borra y regenera, sin dejar rastro
-- del motivo— o ir omitiéndolas mes por mes. Editar es además el camino por
-- el que en septiembre de 2026 se sobrescribió la solicitud de un cliente.
--
-- Cuando un cliente cancela el servicio, o cuando se unifican varias
-- facturaciones de un mismo cliente en una sola, hace falta un acto explícito
-- que quede registrado: qué se apagó, desde cuándo, por qué, quién lo pidió y
-- quién lo autorizó.
--
-- QUÉ HACE
-- 1. Agrega tres estados a `ordenes_programadas`:
--      Retenida → se pidió la pausa/cancelación, esperando autorización.
--                 No se puede facturar mientras tanto. Existe porque si el
--                 cliente cancela el 17 y la factura sale el 18, no se puede
--                 esperar a que alguien apruebe.
--      Pausada  → suspensión temporal aprobada.
--      Anulada  → cancelación definitiva aprobada.
-- 2. Agrega dos estados a `solicitudes_facturacion`: Pausada y Cancelada.
-- 3. Crea `facturacion_suspensiones`, que es a la vez la cola de autorización
--    y la bitácora permanente.
--
-- NOTA SOBRE `ordenes_afectadas`
-- Guarda los ids exactos de las órdenes retenidas. Gracias a eso, un rechazo
-- devuelve a Pendiente esas y solo esas: si entre la solicitud y la decisión
-- el cliente contrató algo más, las órdenes nuevas no se ven arrastradas.
--
-- NOTA SOBRE LA AUTORIZACIÓN
-- Quién puede aprobar se valida en el navegador (constante FAC_AUTORIZADORES
-- en index.html), no en la base. Es consistente con el resto del sistema,
-- pero significa que alguien con conocimientos técnicos podría escribir
-- directo contra Supabase saltándose el control. Para blindarlo de verdad
-- haría falta una función `security definer` que valide el correo del lado
-- del servidor.
--
-- PARA DESHACERLO
-- Antes de quitar los estados hay que devolver a 'Pendiente' las órdenes que
-- estén en Retenida/Pausada/Anulada, o el CHECK nuevo las rechaza.
-- ═══════════════════════════════════════════════════════════════════════

begin;

-- 1. Estados nuevos en las órdenes programadas
alter table public.ordenes_programadas
  drop constraint if exists ordenes_programadas_estado_check;

alter table public.ordenes_programadas
  add constraint ordenes_programadas_estado_check
  check (estado = any (array[
    'Pendiente','Facturada','Omitida','Retenida','Pausada','Anulada'
  ]));

-- 2. Estados nuevos en la solicitud
--    Ojo: 'Facturada %' es un patrón, no un valor fijo. El estado real que
--    guarda el CRM es 'Facturada Noviembre 2026' y similares.
alter table public.solicitudes_facturacion
  drop constraint if exists solicitudes_facturacion_estado_check;

alter table public.solicitudes_facturacion
  add constraint solicitudes_facturacion_estado_check
  check (
    estado = any (array[
      'Pendiente','Enviada','Rechazada','Completada','Pausada','Cancelada'
    ])
    or estado like 'Facturada %'
  );

-- 3. Bitácora y cola de autorización
create table if not exists public.facturacion_suspensiones (
  id                      uuid primary key default gen_random_uuid(),
  consecutivo             text not null references public.solicitudes_facturacion(consecutivo),
  empresa                 text,
  nit                     varchar,
  tipo                    text not null check (tipo in ('Pausa','Cancelacion')),
  motivo                  text not null,
  desde_fecha             date not null,
  hasta_fecha             date,
  estado                  text not null default 'Pendiente'
                          check (estado in ('Pendiente','Aprobada','Rechazada','Revertida')),
  ordenes_afectadas       jsonb  not null default '[]'::jsonb,
  total_retenido          numeric default 0,
  solicitado_por          text,
  solicitado_por_id       uuid references auth.users(id),
  solicitado_at           timestamptz not null default now(),
  autorizado_por          text,
  autorizado_por_id       uuid references auth.users(id),
  autorizado_at           timestamptz,
  comentario_autorizacion text,
  created_at              timestamptz not null default now()
);

create index if not exists idx_fsusp_consecutivo on public.facturacion_suspensiones (consecutivo);
create index if not exists idx_fsusp_estado      on public.facturacion_suspensiones (estado);

-- Una sola suspensión en curso por consecutivo. Sin esto, dos personas
-- podrían pedir la pausa del mismo cliente y retener las órdenes dos veces,
-- dejando la segunda bitácora apuntando a órdenes que ya estaban retenidas.
create unique index if not exists idx_fsusp_una_pendiente
  on public.facturacion_suspensiones (consecutivo)
  where estado = 'Pendiente';

-- 4. Acceso: cualquier usuario autenticado del CRM
alter table public.facturacion_suspensiones enable row level security;

drop policy if exists fsusp_rw on public.facturacion_suspensiones;
create policy fsusp_rw on public.facturacion_suspensiones
  for all to authenticated using (true) with check (true);

commit;
