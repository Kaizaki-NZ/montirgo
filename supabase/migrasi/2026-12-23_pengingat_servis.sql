-- Pengingat servis: km servis terakhir per kendaraan & paket.
--
-- Untuk proyek Supabase yang SUDAH menjalankan 2026-12-23_batas_km_jatah.sql.
-- Proyek baru cukup memakai schema.sql + seed.sql. Aman dijalankan ulang.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama dengan schema.sql bagian 2.3b dan 16.

-- 2.3b maintenance_reminders: servis terakhir per kendaraan & paket, dasar layar
-- Pengingat Servis. Target berikutnya = last_service_km + interval_km (dihitung
-- di aplikasi). Hanya diisi lewat bagian 16.
create table if not exists public.maintenance_reminders (
  id                uuid primary key default gen_random_uuid(),
  vehicle_id        uuid not null references public.vehicles (id) on delete cascade,
  catalog_id        uuid not null references public.service_catalog (id) on delete cascade,
  last_service_km   integer not null check (last_service_km between 0 and 2000000),
  last_service_date date,                            -- null = pelanggan tidak ingat
  -- true = diisi sendiri oleh pelanggan, false = dicatat dari servis selesai.
  is_manual         boolean not null default false,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),

  unique (vehicle_id, catalog_id)
);

-- Fungsi bantu internal: odometer servis terakhir (km), dari order dan booking
-- dealer selesai serta isian pelanggan. Null bila belum pernah dicatat.
create or replace function public.last_odometer(p_vehicle_id uuid)
returns integer
language sql stable security definer set search_path = ''
as $$
  select max(km)::integer from (
    select odometer_km as km from public.orders
    where vehicle_id = p_vehicle_id and status = 'completed'
    union all
    select odometer_km from public.dealer_bookings
    where vehicle_id = p_vehicle_id and status = 'completed'
    union all
    select last_service_km from public.maintenance_reminders
    where vehicle_id = p_vehicle_id
  ) catatan;
$$;

-- 16.1 Pencatatan otomatis -------------------------------------------------------

-- Fungsi bantu internal: mencatat servis selesai. p_catalog_id null = semua
-- paket Servis Berkala untuk jenis kendaraan itu. Catatan yang lebih baru
-- tidak ditimpa.
create or replace function public.record_service(
  p_vehicle_id uuid, p_catalog_id uuid, p_km integer, p_date date
)
returns void
language sql security definer set search_path = ''
as $$
  insert into public.maintenance_reminders as r
    (vehicle_id, catalog_id, last_service_km, last_service_date, is_manual)
  select v.id, c.id, p_km, p_date, false
  from public.vehicles v
  join public.service_catalog c on c.vehicle_type = v.type
  where v.id = p_vehicle_id
    and c.service_type = 'routine' and c.interval_km is not null
    and (c.id = p_catalog_id or (p_catalog_id is null and c.is_active))
    and p_km between 0 and 2000000
  on conflict (vehicle_id, catalog_id) do update
  set last_service_km   = excluded.last_service_km,
      last_service_date = excluded.last_service_date,
      is_manual         = false,
      updated_at        = now()
  where r.last_service_date is null or r.last_service_date <= excluded.last_service_date;
$$;

-- Servis Berkala oleh mitra: hanya paket yang dikerjakan.
create or replace function public.record_order_service()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.record_service(new.vehicle_id, new.package_id, new.odometer_km,
    (coalesce(new.completed_at, now()) at time zone 'Asia/Jakarta')::date);
  return null;
end;
$$;

create or replace trigger orders_catat_servis
  after insert or update of status on public.orders
  for each row
  when (new.status = 'completed' and new.service_type = 'routine'
        and not new.needs_towing and new.odometer_km is not null)
  execute function public.record_order_service();

-- Servis di dealer sudah termasuk oli & filter, jadi semua paket ikut tercatat.
create or replace function public.record_dealer_service()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.record_service(new.vehicle_id, null, new.odometer_km,
    (now() at time zone 'Asia/Jakarta')::date);
  return null;
end;
$$;

create or replace trigger dealer_bookings_catat_servis
  after update of status on public.dealer_bookings
  for each row
  when (new.status = 'completed' and old.status <> 'completed')
  execute function public.record_dealer_service();

-- 16.2 Isian pelanggan ------------------------------------------------------------

-- Pelanggan mengisi km servis terakhir di luar MontirGo. p_catalog_id null =
-- semua paket; p_km null = isian dihapus. Paket yang sudah tercatat dari servis
-- selesai tidak ditimpa.
create or replace function public.set_last_service(
  p_vehicle_id uuid,
  p_km         integer,
  p_date       date default null,
  p_catalog_id uuid default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.vehicles where id = p_vehicle_id and user_id = auth.uid()
  ) then
    raise exception 'Kendaraan tidak ditemukan di Garasi kamu.' using errcode = '42501';
  end if;
  if p_km is null then
    delete from public.maintenance_reminders
    where vehicle_id = p_vehicle_id and is_manual
      and (p_catalog_id is null or catalog_id = p_catalog_id);
    return;
  end if;
  if p_km not between 0 and 2000000 then
    raise exception 'Isi km antara 0 dan 2.000.000.' using errcode = '22023';
  end if;
  if p_date > (now() at time zone 'Asia/Jakarta')::date then
    raise exception 'Tanggal servis terakhir tidak boleh lewat dari hari ini.' using errcode = '22023';
  end if;

  insert into public.maintenance_reminders as r
    (vehicle_id, catalog_id, last_service_km, last_service_date, is_manual)
  select v.id, c.id, p_km, p_date, true
  from public.vehicles v
  join public.service_catalog c on c.vehicle_type = v.type
  where v.id = p_vehicle_id
    and c.service_type = 'routine' and c.interval_km is not null and c.is_active
    and (p_catalog_id is null or c.id = p_catalog_id)
  on conflict (vehicle_id, catalog_id) do update
  set last_service_km   = excluded.last_service_km,
      last_service_date = excluded.last_service_date,
      updated_at        = now()
  where r.is_manual;
end;
$$;

-- 16.3 RLS dan hak akses ------------------------------------------------------------

alter table public.maintenance_reminders enable row level security;

drop policy if exists "pengingat servis: pemilik kendaraan atau admin boleh baca"
  on public.maintenance_reminders;
create policy "pengingat servis: pemilik kendaraan atau admin boleh baca"
  on public.maintenance_reminders for select to authenticated
  using (public.is_admin() or exists (
    select 1 from public.vehicles v where v.id = vehicle_id and v.user_id = auth.uid()
  ));

revoke all on public.maintenance_reminders from anon, authenticated;
grant select on public.maintenance_reminders to authenticated;
grant all on public.maintenance_reminders to service_role;

revoke execute on function
  public.record_service(uuid, uuid, integer, date),
  public.record_order_service(),
  public.record_dealer_service()
from public, anon, authenticated;
revoke execute on function public.set_last_service(uuid, integer, date, uuid) from public, anon;
grant execute on function public.set_last_service(uuid, integer, date, uuid) to authenticated;

-- 16.4 Riwayat yang sudah ada -----------------------------------------------------
-- Diurutkan dari yang lama supaya servis terbaru yang tersimpan.
do $$
declare
  v record;
begin
  for v in
    select vehicle_id, package_id as paket, odometer_km as km, completed_at as waktu
    from public.orders
    where status = 'completed' and service_type = 'routine' and not needs_towing
      and vehicle_id is not null and odometer_km is not null
    union all
    select vehicle_id, null, odometer_km, updated_at
    from public.dealer_bookings
    where status = 'completed' and vehicle_id is not null
    order by waktu
  loop
    perform public.record_service(v.vehicle_id, v.paket, v.km,
      (v.waktu at time zone 'Asia/Jakarta')::date);
  end loop;
end;
$$;

notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
