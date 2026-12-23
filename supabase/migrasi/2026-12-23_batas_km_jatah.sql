-- Batas km jatah servis gratis dealer benar-benar dicek saat booking.
--
-- Untuk proyek Supabase yang SUDAH menjalankan 2026-12-23_dealer_resmi.sql.
-- Proyek baru cukup memakai schema.sql + seed.sql. Aman dijalankan ulang.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama dengan schema.sql bagian 15.

-- Fungsi bantu internal: odometer servis terakhir (km), dari order dan booking
-- dealer selesai. Null bila belum pernah dicatat.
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
  ) catatan;
$$;

create or replace function public.create_dealer_booking(
  p_dealer_id       uuid,
  p_vehicle_id      uuid,
  p_mode            public.dealer_service_mode,
  p_is_free_service boolean,
  p_scheduled_at    timestamptz,
  p_notes           text default null,
  p_visit_lat       double precision default null,
  p_visit_lng       double precision default null,
  p_visit_address   text default null
)
returns public.dealer_bookings
language plpgsql security definer set search_path = ''
as $$
declare
  v_kendaraan public.vehicles%rowtype;
  v_dealer    public.dealers%rowtype;
  v_booking   public.dealer_bookings%rowtype;
  v_gratis    boolean := coalesce(p_is_free_service, false);
  v_rumah     boolean := p_mode = 'home_visit';
  v_odometer  integer;
  v_kode      text;
begin
  -- Kendaraan dikunci: jatah gratisnya tidak bisa dipakai dua booking sekaligus.
  select * into v_kendaraan from public.vehicles
  where id = p_vehicle_id and user_id = auth.uid()
  for update;
  if not found then
    raise exception 'Kendaraan tidak ditemukan di Garasimu.' using errcode = '42501';
  end if;

  select * into v_dealer from public.dealers where id = p_dealer_id;
  if not found then
    raise exception 'Dealer tidak ditemukan.';
  end if;
  if lower(v_dealer.brand) <> lower(trim(v_kendaraan.brand))
     or v_dealer.vehicle_type <> v_kendaraan.type then
    raise exception 'Dealer ini tidak melayani merek kendaraanmu.';
  end if;
  if exists (select 1 from public.dealer_bookings
             where vehicle_id = v_kendaraan.id
               and status in ('confirmed', 'vehicle_received', 'in_progress')) then
    raise exception 'Kendaraan ini masih punya booking dealer yang berjalan.';
  end if;
  if v_gratis and v_kendaraan.free_service_used >= coalesce(v_kendaraan.free_service_total, 0) then
    raise exception 'Jatah servis gratis kendaraan ini sudah habis.';
  end if;
  -- Batas km dari dealer; tepat di batas masih boleh. Kosong = tanpa batas.
  v_odometer := public.last_odometer(v_kendaraan.id);
  if v_gratis and v_odometer > v_kendaraan.free_service_max_km then
    raise exception 'Jatah servis gratis hanya berlaku sampai % km, sedangkan odometer terakhir % km.',
      replace(to_char(v_kendaraan.free_service_max_km, 'FM999,999,999'), ',', '.'),
      replace(to_char(v_odometer, 'FM999,999,999'), ',', '.');
  end if;
  if v_rumah and not v_dealer.offers_home_service then
    raise exception 'Dealer ini tidak melayani servis ke rumah.';
  end if;
  if v_rumah and (p_visit_lat is null or p_visit_lng is null) then
    raise exception 'Tentukan lokasi servis ke rumah dulu.';
  end if;

  perform public.claim_dealer_slot(p_dealer_id, p_scheduled_at);

  loop
    v_kode := 'DLR-' || to_char(now() at time zone 'Asia/Jakarta', 'YYMM') || '-'
              || lpad(floor(random() * 10000)::integer::text, 4, '0');
    exit when not exists (select 1 from public.dealer_bookings where booking_code = v_kode);
  end loop;

  insert into public.dealer_bookings
    (booking_code, customer_id, vehicle_id, dealer_id, mode, is_free_service, free_service_number,
     scheduled_at, notes, visit_lat, visit_lng, visit_address,
     service_fee, home_service_fee, est_parts_price)
  values
    (v_kode, auth.uid(), v_kendaraan.id, v_dealer.id, p_mode, v_gratis,
     case when v_gratis then v_kendaraan.free_service_used + 1 end,
     p_scheduled_at, nullif(trim(p_notes), ''),
     case when v_rumah then p_visit_lat end, case when v_rumah then p_visit_lng end,
     case when v_rumah then nullif(trim(p_visit_address), '') end,
     case when v_gratis then 0 else v_dealer.regular_price end,
     case when v_rumah then v_dealer.home_service_fee else 0 end,
     v_dealer.est_parts_price)
  returning * into v_booking;
  return v_booking;
end;
$$;

revoke execute on function public.last_odometer(uuid) from public, anon, authenticated;

-- Honda Beat contoh milik Rina: batas 4.000 km tidak cocok dengan odometernya
-- (12.450 km ke atas), jadi dinaikkan. Kendaraan lain tidak disentuh, begitu
-- juga Beat ini bila batasnya sudah diubah sendiri.
update public.vehicles set free_service_max_km = 16000
where id = '00000000-0000-4000-b000-000000000001' and free_service_max_km = 4000;

notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
