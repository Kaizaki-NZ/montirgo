-- Servis di Dealer Resmi (simulasi): dealer contoh, slot jam, booking, tiket.
--
-- Untuk proyek Supabase yang SUDAH memakai schema.sql versi sebelumnya (dan
-- migrasi 2026-12-22_pendaftaran_mitra.sql). Proyek baru cukup memakai
-- schema.sql + seed.sql. Aman dijalankan ulang dan tidak menghapus data.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama persis dengan yang ada di schema.sql bagian 15 dan seed.sql bagian 10.

-- -----------------------------------------------------------------------------
-- 15. Servis di Dealer Resmi (M7, simulasi)
-- -----------------------------------------------------------------------------
-- Tidak ada sambungan ke dealer sungguhan: nama dealer pelesetan, booking
-- langsung dikonfirmasi, dan status dimajukan lewat tombol simulasi. Jam buka
-- dealer selalu dihitung dalam WIB (Asia/Jakarta), apa pun zona waktu HP.

-- 15.1 Tabel --------------------------------------------------------------------

create table if not exists public.dealers (
  id                  uuid primary key default gen_random_uuid(),
  name                text not null,
  brand               text not null,                 -- merek yang dilayani, mis. 'Honda'
  vehicle_type        public.vehicle_type not null,
  address             text not null,
  lat                 double precision not null,
  lng                 double precision not null,
  rating              numeric(2, 1) not null default 0,
  offers_home_service boolean not null default false,
  home_service_fee    integer not null default 0,    -- biaya kunjungan, Rupiah
  regular_price       integer not null,              -- jasa servis tanpa jatah gratis
  est_parts_price     integer not null default 0,    -- perkiraan suku cadang
  open_hour           integer not null default 8,
  close_hour          integer not null default 16,   -- slot terakhir = close_hour - 1
  slot_capacity       integer not null default 2,

  constraint dealers_jam_wajar
    check (open_hour between 0 and 23 and close_hour between open_hour + 1 and 24),
  constraint dealers_harga_wajar
    check (home_service_fee >= 0 and regular_price >= 0 and est_parts_price >= 0),
  constraint dealers_kapasitas_wajar check (slot_capacity >= 1)
);

-- Booking dealer terpisah dari orders: tidak ada mitra, pelacakan, atau
-- pembayaran di aplikasi. Hanya diubah lewat RPC 15.3.
create table if not exists public.dealer_bookings (
  id                  uuid primary key default gen_random_uuid(),
  booking_code        text not null unique,          -- mis. DLR-2612-0457
  customer_id         uuid not null references public.profiles (id),
  vehicle_id          uuid references public.vehicles (id) on delete set null,
  dealer_id           uuid not null references public.dealers (id),
  mode                public.dealer_service_mode not null,
  is_free_service     boolean not null default false,
  free_service_number integer,                       -- jatah gratis ke berapa
  scheduled_at        timestamptz not null,
  notes               text check (char_length(notes) <= 300),
  visit_lat           double precision,              -- hanya servis ke rumah
  visit_lng           double precision,
  visit_address       text,
  service_fee         integer not null,              -- harga saat booking
  home_service_fee    integer not null default 0,
  est_parts_price     integer not null default 0,
  status              public.dealer_booking_status not null default 'confirmed',
  cancel_reason       text,
  odometer_km         integer check (odometer_km between 0 and 2000000),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),

  constraint dealer_bookings_rumah_wajib_lokasi
    check (mode <> 'home_visit' or (visit_lat is not null and visit_lng is not null)),
  constraint dealer_bookings_gratis_bernomor
    check (is_free_service = (free_service_number is not null)),
  constraint dealer_bookings_selesai_lengkap
    check (status <> 'completed' or odometer_km is not null)
);

create index if not exists dealer_bookings_customer_idx
  on public.dealer_bookings (customer_id, created_at desc);
create index if not exists dealer_bookings_slot_idx
  on public.dealer_bookings (dealer_id, scheduled_at)
  where status in ('confirmed', 'vehicle_received', 'in_progress');
-- Satu kendaraan hanya punya satu booking berjalan (jatah gratis tidak terpakai dua kali).
create unique index if not exists dealer_bookings_satu_per_kendaraan
  on public.dealer_bookings (vehicle_id)
  where status in ('confirmed', 'vehicle_received', 'in_progress');

create or replace trigger dealer_bookings_set_updated_at before update on public.dealer_bookings
  for each row execute function public.set_updated_at();

-- 15.2 Slot jam dan daftar dealer -------------------------------------------------

-- Jam yang masih bisa dipesan pada satu tanggal, minimal 1 jam dari sekarang.
-- is_full = booking berjalan di jam itu sudah mencapai kapasitas dealer.
create or replace function public.dealer_slots(p_dealer_id uuid, p_date date)
returns table (starts_at timestamptz, is_full boolean)
language sql stable security definer set search_path = ''
as $$
  select s.mulai,
         (select count(*) from public.dealer_bookings b
          where b.dealer_id = d.id and b.scheduled_at = s.mulai
            and b.status in ('confirmed', 'vehicle_received', 'in_progress')) >= d.slot_capacity
  from public.dealers d
  cross join lateral generate_series(d.open_hour, d.close_hour - 1) as g (jam)
  cross join lateral (
    select (p_date + make_interval(hours => g.jam)) at time zone 'Asia/Jakarta' as mulai
  ) s
  where auth.uid() is not null
    and d.id = p_dealer_id
    and s.mulai >= now() + interval '1 hour'
  order by s.mulai;
$$;

-- Dealer yang melayani merek & jenis kendaraan ini, yang terdekat dulu.
-- next_slot = jam kosong terdekat dalam 7 hari (null bila penuh semua).
create or replace function public.nearby_dealers(
  p_vehicle_id uuid,
  p_lat        double precision,
  p_lng        double precision
)
returns table (
  id                  uuid,
  name                text,
  brand               text,
  vehicle_type        public.vehicle_type,
  address             text,
  lat                 double precision,
  lng                 double precision,
  rating              numeric,
  offers_home_service boolean,
  home_service_fee    integer,
  regular_price       integer,
  est_parts_price     integer,
  distance_km         numeric,
  next_slot           timestamptz
)
language sql stable security definer set search_path = ''
as $$
  select d.id, d.name, d.brand, d.vehicle_type, d.address, d.lat, d.lng, d.rating,
         d.offers_home_service, d.home_service_fee, d.regular_price, d.est_parts_price,
         round((public.haversine_km(p_lat, p_lng, d.lat, d.lng) * 1.3)::numeric, 1) as distance_km,
         (select min(s.starts_at)
          from generate_series(0, 7) as h (hari)
          cross join lateral public.dealer_slots(
            d.id, (now() at time zone 'Asia/Jakarta')::date + h.hari) s
          where not s.is_full) as next_slot
  from public.vehicles v
  join public.dealers d on lower(d.brand) = lower(trim(v.brand)) and d.vehicle_type = v.type
  where v.id = p_vehicle_id and v.user_id = auth.uid()
  order by distance_km, d.rating desc;
$$;

-- 15.3 RPC booking ----------------------------------------------------------------

-- Fungsi bantu internal: mengunci dealer lalu memastikan jamnya masih kosong,
-- supaya dua orang tidak mendapat slot terakhir yang sama.
create or replace function public.claim_dealer_slot(
  p_dealer_id    uuid,
  p_scheduled_at timestamptz,
  p_kecuali      uuid default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_dealer public.dealers%rowtype;
  v_lokal  timestamp := p_scheduled_at at time zone 'Asia/Jakarta';
begin
  select * into v_dealer from public.dealers where id = p_dealer_id for update;
  if not found then
    raise exception 'Dealer tidak ditemukan.';
  end if;
  if p_scheduled_at is null
     or v_lokal <> date_trunc('hour', v_lokal)
     or extract(hour from v_lokal) not between v_dealer.open_hour and v_dealer.close_hour - 1 then
    raise exception 'Dealer tidak melayani jam itu. Pilih jam lain.';
  end if;
  if p_scheduled_at < now() + interval '1 hour' then
    raise exception 'Jadwal itu sudah terlalu dekat. Pilih jam lain.';
  end if;
  if p_scheduled_at > now() + interval '14 days' then
    raise exception 'Jadwal paling jauh 14 hari dari sekarang.';
  end if;
  if (select count(*) from public.dealer_bookings
      where dealer_id = p_dealer_id and scheduled_at = p_scheduled_at
        and id is distinct from p_kecuali
        and status in ('confirmed', 'vehicle_received', 'in_progress')) >= v_dealer.slot_capacity then
    raise exception 'Jam itu baru saja penuh. Pilih jam lain.';
  end if;
end;
$$;

-- Fungsi bantu internal: booking milik pemanggil, dikunci untuk diubah.
create or replace function public.own_dealer_booking(p_booking_id uuid)
returns public.dealer_bookings
language plpgsql security definer set search_path = ''
as $$
declare
  v_booking public.dealer_bookings%rowtype;
begin
  select * into v_booking from public.dealer_bookings
  where id = p_booking_id and customer_id = auth.uid()
  for update;
  if not found then
    raise exception 'Booking tidak ditemukan.' using errcode = '42501';
  end if;
  return v_booking;
end;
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

create or replace function public.reschedule_dealer_booking(p_booking_id uuid, p_scheduled_at timestamptz)
returns public.dealer_bookings
language plpgsql security definer set search_path = ''
as $$
declare
  v_booking public.dealer_bookings%rowtype := public.own_dealer_booking(p_booking_id);
begin
  if v_booking.status <> 'confirmed' then
    raise exception 'Jadwal tidak bisa diubah lagi karena kendaraan sudah diterima dealer.';
  end if;
  perform public.claim_dealer_slot(v_booking.dealer_id, p_scheduled_at, v_booking.id);
  update public.dealer_bookings set scheduled_at = p_scheduled_at
  where id = v_booking.id returning * into v_booking;
  return v_booking;
end;
$$;

create or replace function public.cancel_dealer_booking(p_booking_id uuid, p_reason text)
returns public.dealer_bookings
language plpgsql security definer set search_path = ''
as $$
declare
  v_booking public.dealer_bookings%rowtype := public.own_dealer_booking(p_booking_id);
begin
  if v_booking.status <> 'confirmed' then
    raise exception 'Booking tidak bisa dibatalkan lagi.';
  end if;
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'Pilih alasan pembatalan dulu.';
  end if;
  update public.dealer_bookings set status = 'cancelled', cancel_reason = left(trim(p_reason), 200)
  where id = v_booking.id returning * into v_booking;
  return v_booking;
end;
$$;

-- Simulasi petugas dealer: memajukan status satu langkah. Saat selesai,
-- odometer dicatat dan jatah servis gratis terpakai satu.
create or replace function public.advance_dealer_booking(p_booking_id uuid, p_odometer_km integer default null)
returns public.dealer_bookings
language plpgsql security definer set search_path = ''
as $$
declare
  v_booking  public.dealer_bookings%rowtype := public.own_dealer_booking(p_booking_id);
  v_berikut  public.dealer_booking_status;
begin
  v_berikut := case v_booking.status
                 when 'confirmed'        then 'vehicle_received'::public.dealer_booking_status
                 when 'vehicle_received' then 'in_progress'::public.dealer_booking_status
                 when 'in_progress'      then 'completed'::public.dealer_booking_status
               end;
  if v_berikut is null then
    raise exception 'Booking ini sudah selesai atau dibatalkan.';
  end if;
  if v_berikut = 'completed' and (p_odometer_km is null or p_odometer_km not between 0 and 2000000) then
    raise exception 'Isi odometer kendaraan (km) dulu.';
  end if;

  update public.dealer_bookings
  set status = v_berikut,
      odometer_km = case when v_berikut = 'completed' then p_odometer_km else odometer_km end
  where id = v_booking.id returning * into v_booking;

  if v_berikut = 'completed' and v_booking.is_free_service then
    update public.vehicles
    set free_service_used = free_service_used + 1
    where id = v_booking.vehicle_id and free_service_used < free_service_total;
  end if;
  return v_booking;
end;
$$;

-- 15.4 RLS dan hak akses ------------------------------------------------------------

alter table public.dealers         enable row level security;
alter table public.dealer_bookings enable row level security;

drop policy if exists "dealer: semua pengguna boleh baca" on public.dealers;
create policy "dealer: semua pengguna boleh baca"
  on public.dealers for select to authenticated
  using (true);

drop policy if exists "dealer: hanya admin mengubah" on public.dealers;
create policy "dealer: hanya admin mengubah"
  on public.dealers for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "booking dealer: pemilik atau admin boleh baca" on public.dealer_bookings;
create policy "booking dealer: pemilik atau admin boleh baca"
  on public.dealer_bookings for select to authenticated
  using (customer_id = auth.uid() or public.is_admin());

revoke all on public.dealers, public.dealer_bookings from anon, authenticated;
grant select, insert, update, delete on public.dealers to authenticated;
grant select on public.dealer_bookings to authenticated;
grant all on public.dealers, public.dealer_bookings to service_role;

revoke execute on function
  public.claim_dealer_slot(uuid, timestamptz, uuid),
  public.own_dealer_booking(uuid)
from public, anon, authenticated;

revoke execute on function
  public.dealer_slots(uuid, date),
  public.nearby_dealers(uuid, double precision, double precision),
  public.create_dealer_booking(uuid, uuid, public.dealer_service_mode, boolean, timestamptz, text,
                               double precision, double precision, text),
  public.reschedule_dealer_booking(uuid, timestamptz),
  public.cancel_dealer_booking(uuid, text),
  public.advance_dealer_booking(uuid, integer)
from public, anon;
grant execute on function
  public.dealer_slots(uuid, date),
  public.nearby_dealers(uuid, double precision, double precision),
  public.create_dealer_booking(uuid, uuid, public.dealer_service_mode, boolean, timestamptz, text,
                               double precision, double precision, text),
  public.reschedule_dealer_booking(uuid, timestamptz),
  public.cancel_dealer_booking(uuid, text),
  public.advance_dealer_booking(uuid, integer)
to authenticated;

-- 8.2 Alat demo: memindahkan semua mitra contoh (is_demo) dan dealer ke sebaran
--     acak 0,5–3 km dari posisi pemanggil, supaya demo bisa di mana saja.
--     Hanya untuk akun demo. Mengembalikan jumlah mitra yang dipindah.
create or replace function public.demo_place_near_me(p_lat double precision, p_lng double precision)
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  v_jumlah integer;
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and is_demo) then
    raise exception 'Hanya untuk akun demo.' using errcode = '42501';
  end if;

  -- Titik acak: jarak 0,5–3 km, arah 0–360°. 1° lintang ≈ 111 km.
  with acak as (
    select d.id,
           0.5 + random() * 2.5      as jarak_km,
           random() * 2 * pi()       as arah
    from public.dealers d
  )
  update public.dealers d
  set lat = p_lat + (a.jarak_km / 111.0) * cos(a.arah),
      lng = p_lng + (a.jarak_km / (111.0 * cos(radians(p_lat)))) * sin(a.arah)
  from acak a
  where d.id = a.id;

  with acak as (
    select p.id,
           0.5 + random() * 2.5      as jarak_km,
           random() * 2 * pi()       as arah
    from public.profiles p
    where p.is_demo and p.role = 'partner'
  )
  insert into public.partner_presence (partner_id, lat, lng, updated_at)
  select id,
         p_lat + (jarak_km / 111.0) * cos(arah),
         p_lng + (jarak_km / (111.0 * cos(radians(p_lat)))) * sin(arah),
         now()
  from acak
  on conflict (partner_id) do update
    set lat = excluded.lat, lng = excluded.lng, updated_at = excluded.updated_at;

  get diagnostics v_jumlah = row_count;
  return v_jumlah;
end;
$$;

-- -----------------------------------------------------------------------------
-- 10. Dealer resmi contoh (nama pelesetan, bukan dealer sungguhan)
-- -----------------------------------------------------------------------------
-- Koordinat sementara di Yogyakarta; dipindah oleh demo_place_near_me.
insert into public.dealers
  (id, name, brand, vehicle_type, address, lat, lng, rating,
   offers_home_service, home_service_fee, regular_price, est_parts_price, slot_capacity)
values
  ('00000000-0000-4000-c000-000000000001', 'AHAZZ Sinar Jaya Motor', 'Honda', 'motor',
   'Jl. Kaliurang Km 6, Sleman', -7.7560, 110.3790, 4.8, true, 25000, 75000, 45000, 2),
  ('00000000-0000-4000-c000-000000000002', 'AHAZZ Kaliurang', 'Honda', 'motor',
   'Jl. Kaliurang Km 9, Sleman', -7.7330, 110.3860, 4.6, false, 0, 70000, 45000, 1),
  ('00000000-0000-4000-c000-000000000003', 'Hondo Motor Magelang', 'Honda', 'motor',
   'Jl. Magelang Km 5, Sleman', -7.7610, 110.3610, 4.7, true, 30000, 80000, 50000, 2),
  ('00000000-0000-4000-c000-000000000004', 'Yamaho Mitra Gejayan', 'Yamaha', 'motor',
   'Jl. Gejayan No. 21, Sleman', -7.7740, 110.3900, 4.7, true, 25000, 75000, 50000, 2),
  ('00000000-0000-4000-c000-000000000005', 'Toyoto Ringroad Utara', 'Toyota', 'mobil',
   'Jl. Ringroad Utara No. 88, Sleman', -7.7590, 110.4000, 4.7, true, 75000, 350000, 425000, 2),
  ('00000000-0000-4000-c000-000000000006', 'Hondo Mobil Janti', 'Honda', 'mobil',
   'Jl. Janti No. 12, Bantul', -7.8010, 110.4080, 4.5, false, 0, 375000, 450000, 2)
on conflict (id) do nothing;

-- Aplikasi (PostgREST) langsung mengenali tabel & fungsi baru.
notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
