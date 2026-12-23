-- =============================================================================
-- MontirGo — skema database Lapis 1 (M1)
-- =============================================================================
-- Jalankan sekali di proyek Supabase BARU: Dashboard → SQL Editor → tempel isi
-- file ini → Run. Setelah itu jalankan seed.sql (lihat supabase/README.md).
--
-- Rujukan: docs/2026-12-17-desain-teknis.md bagian 3 (skema), 4 (tarif).
-- Perubahan setelah M1 juga ada di folder migrasi/ untuk proyek yang sudah berjalan.
--
-- Prinsip:
-- 1. Aturan penting ditegakkan di database (RLS, trigger, RPC), bukan di UI saja.
-- 2. Klien TIDAK BOLEH mengubah tabel orders secara langsung. Semua perubahan
--    status lewat fungsi RPC di bagian 7.
-- 3. Data lokasi mitra privat (UU PDP): pelanggan hanya menerima jarak.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. Enum (nilai tetap)
-- -----------------------------------------------------------------------------
-- Semua enum dibuat sekarang, termasuk yang baru dipakai di Lapis 2–3, supaya
-- migrasi berikutnya tidak perlu mengubah tipe yang sudah ada.

create type public.user_role             as enum ('customer', 'partner', 'admin');
create type public.partner_type          as enum ('montir', 'bengkel', 'towing');
create type public.verification_status   as enum ('draft', 'pending_verification', 'needs_revision',
                                                   'verified', 'rejected', 'suspended');
create type public.vehicle_type          as enum ('motor', 'mobil');
create type public.service_type          as enum ('emergency', 'routine', 'towing');
create type public.order_status          as enum ('searching', 'accepted', 'on_the_way',
                                                   'in_progress', 'completed', 'cancelled');
create type public.payment_method        as enum ('cash', 'digital');
-- unpaid   : belum dibayar (Tunai sebelum order selesai)
-- held     : dana digital ditahan aplikasi (simulasi payment gateway)
-- paid     : uang sudah diterima mitra
-- refunded : dana digital dikembalikan karena order batal
create type public.payment_status        as enum ('unpaid', 'held', 'paid', 'refunded');
create type public.dealer_booking_status as enum ('confirmed', 'vehicle_received', 'in_progress',
                                                   'completed', 'cancelled');
create type public.dealer_service_mode   as enum ('at_dealer', 'home_visit');


-- -----------------------------------------------------------------------------
-- 2. Tabel
-- -----------------------------------------------------------------------------

-- 2.1 profiles: satu baris per akun. Dibuat otomatis oleh trigger
--     handle_new_user (bagian 5). Sumber tunggal status verifikasi mitra.
create table public.profiles (
  id                  uuid primary key,                 -- = auth.users.id; dihapus lewat bagian 19
  full_name           text not null default '',
  phone               text,
  role                public.user_role not null default 'customer',
  partner_type        public.partner_type,
  avatar_url          text,
  is_online           boolean not null default false,
  is_demo             boolean not null default false,   -- akun & mitra contoh untuk demo
  rating_avg          numeric(3, 2) not null default 0,
  rating_count        integer not null default 0,
  verification_status public.verification_status,       -- hanya untuk mitra
  verified_at         timestamptz,
  is_probation        boolean not null default false,
  service_radius_km   integer not null default 10,
  vehicle_types       public.vehicle_type[] not null default '{motor,mobil}',
  consent_version     text,                              -- kebijakan privasi yang disetujui saat Daftar
  consent_at          timestamptz,
  deleted_at          timestamptz,                       -- akun dihapus, datanya sudah disamarkan
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),

  constraint profiles_isi_wajar
    check (char_length(full_name) <= 100 and phone ~ '^[+0-9 -]{0,20}$'
           and char_length(avatar_url) <= 500),
  constraint profiles_partner_type_wajib
    check (role <> 'partner' or partner_type is not null),
  constraint profiles_radius_wajar
    check (service_radius_km between 3 and 20),
  constraint profiles_rating_wajar
    check (rating_avg between 0 and 5 and rating_count >= 0)
);

comment on table public.profiles is
  'Profil pengguna (pelanggan, mitra, admin). Kolom role, verification_status, is_probation, rating_* hanya bisa diubah admin atau fungsi server.';

-- 2.2 vehicles: Garasi pelanggan.
create table public.vehicles (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null references public.profiles (id) on delete cascade,
  type                public.vehicle_type not null,
  brand               text not null,
  model               text not null,
  plate_number        text not null,
  year                integer,
  is_primary          boolean not null default false,
  -- Jatah servis gratis dari dealer (opsional, dipakai di Lapis 3).
  free_service_total  integer,
  free_service_used   integer not null default 0,
  free_service_max_km integer,
  created_at          timestamptz not null default now(),

  constraint vehicles_isi_wajar
    check (char_length(brand) <= 60 and char_length(model) <= 60
           and char_length(plate_number) <= 20),
  constraint vehicles_tahun_wajar
    check (year is null or year between 1980 and 2100),
  constraint vehicles_jatah_wajar
    check (free_service_used >= 0
           and (free_service_total is null or free_service_used <= free_service_total))
);

-- 2.3 service_catalog: daftar paket & tarif dasar. Ditetapkan platform,
--     mitra tidak bisa mengubahnya.
create table public.service_catalog (
  id           uuid primary key default gen_random_uuid(),
  service_type public.service_type not null,
  vehicle_type public.vehicle_type not null,
  name         text not null,
  description  text,
  base_price   integer not null,                 -- Rupiah
  price_per_km integer not null default 0,       -- Rupiah per km
  is_light     boolean not null default false,   -- boleh dikerjakan mitra masa percobaan
  interval_km  integer,                          -- untuk pengingat servis
  is_active    boolean not null default true,

  constraint service_catalog_harga_wajar check (base_price >= 0 and price_per_km >= 0)
);

-- 2.3b maintenance_reminders: servis terakhir per kendaraan & paket, dasar layar
-- Pengingat Servis. Target berikutnya = last_service_km + interval_km (dihitung
-- di aplikasi). Hanya diisi lewat bagian 16.
create table public.maintenance_reminders (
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

-- 2.4 orders: satu tabel untuk tiga jenis layanan (darurat, servis berkala, derek).
create table public.orders (
  id                      uuid primary key default gen_random_uuid(),
  customer_id             uuid not null references public.profiles (id),
  partner_id              uuid references public.profiles (id),
  vehicle_id              uuid references public.vehicles (id) on delete set null,
  service_type            public.service_type not null,
  package_id              uuid not null references public.service_catalog (id),
  status                  public.order_status not null default 'searching',

  pickup_lat              double precision not null,
  pickup_lng              double precision not null,
  pickup_address          text,
  dropoff_lat             double precision,      -- hanya derek
  dropoff_lng             double precision,
  dropoff_address         text,

  issue_category          text,
  issue_description       text,
  issue_photo_path        text,                  -- path di bucket order-photos
  proof_photo_path        text,                  -- foto bukti dari mitra saat selesai
  odometer_km             integer,

  distance_km             numeric(6, 1),         -- estimasi jarak (Haversine × 1,3)
  estimated_price         integer,
  final_price             integer,
  platform_fee            integer,               -- potongan aplikasi 10%
  partner_earning         integer,               -- final_price − platform_fee
  payment_method          public.payment_method,
  payment_status          public.payment_status not null default 'unpaid',
  held_amount             integer,               -- dana digital yang ditahan saat memesan

  scheduled_at            timestamptz,           -- servis berkala
  search_expires_at       timestamptz,           -- batas waktu mencari mitra
  cancel_reason           text,                  -- kode: customer / no_partner / partner_declined
  cancel_note             text,                  -- alasan bebas dari pengguna
  cancelled_by            uuid references public.profiles (id),

  -- Eskalasi ke derek (Lapis 2). Mitra menyarankan, pelanggan menjawab:
  --   needs_towing, belum dijawab     = menunggu jawaban pelanggan
  --   needs_towing, sudah dijawab     = pelanggan setuju
  --   bukan needs_towing, ada jawaban = pelanggan menolak
  needs_towing            boolean not null default false,
  towing_reason           text,
  towing_lat              double precision,      -- tujuan yang disarankan mitra
  towing_lng              double precision,
  towing_address          text,
  towing_answered_at      timestamptz,
  escalated_from_order_id uuid references public.orders (id),

  -- Harga final jauh di atas estimasi (di atas price_limit) harus disetujui
  -- pelanggan dulu. price_status: pending / approved / rejected.
  proposed_price          integer,
  price_reason            text,
  price_status            text check (price_status in ('pending', 'approved', 'rejected')),

  -- Nama saat order ditangani. Riwayat tetap punya nama walau profil lawan
  -- order (dan nomor HP-nya) sudah tidak bisa dibaca lagi.
  customer_name           text,
  partner_name            text,

  accepted_at             timestamptz,
  completed_at            timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),

  constraint orders_derek_wajib_tujuan
    check (service_type <> 'towing' or (dropoff_lat is not null and dropoff_lng is not null)),
  constraint orders_harga_wajar
    check (coalesce(estimated_price, 0) >= 0 and coalesce(final_price, 0) >= 0),
  constraint orders_lokasi_wajar
    check (pickup_lat between -90 and 90 and pickup_lng between -180 and 180
           and dropoff_lat between -90 and 90 and dropoff_lng between -180 and 180
           and distance_km >= 0),
  constraint orders_selesai_lengkap
    check (status <> 'completed'
           or (final_price is not null and proof_photo_path is not null and completed_at is not null))
);

create index orders_customer_idx  on public.orders (customer_id, created_at desc);
create index orders_partner_idx   on public.orders (partner_id, created_at desc);
create index orders_searching_idx on public.orders (service_type) where status = 'searching';

-- 2.5 partner_services: layanan yang dikerjakan seorang mitra (layar 41).
create table public.partner_services (
  partner_id uuid not null references public.profiles (id) on delete cascade,
  catalog_id uuid not null references public.service_catalog (id) on delete cascade,
  primary key (partner_id, catalog_id)
);

-- 2.6 partner_presence: posisi terakhir mitra yang online (di-upsert tiap
--     30 detik). PRIVAT: hanya mitra itu sendiri dan admin yang bisa membaca.
create table public.partner_presence (
  partner_id uuid primary key references public.profiles (id) on delete cascade,
  lat        double precision not null,
  lng        double precision not null,
  updated_at timestamptz not null default now()
);

-- 2.7 partner_locations: posisi mitra selama menangani SATU order. Inilah
--     satu-satunya tempat pelanggan melihat posisi mitra. Dihapus saat order
--     selesai atau dibatalkan.
create table public.partner_locations (
  order_id   uuid primary key references public.orders (id) on delete cascade,
  partner_id uuid not null references public.profiles (id) on delete cascade,
  lat        double precision not null,
  lng        double precision not null,
  heading    double precision,
  updated_at timestamptz not null default now()
);

-- 2.8 reviews: rating & ulasan pelanggan, satu per order.
create table public.reviews (
  id          uuid primary key default gen_random_uuid(),
  order_id    uuid not null unique references public.orders (id) on delete cascade,
  customer_id uuid not null references public.profiles (id),
  partner_id  uuid not null references public.profiles (id),
  rating      integer not null check (rating between 1 and 5),
  comment     text check (char_length(comment) <= 500),
  created_at  timestamptz not null default now()
);

create index reviews_partner_idx on public.reviews (partner_id, created_at desc);

-- 2.9 messages: chat per order antara pelanggan dan mitranya. partner_id =
--     mitra saat pesan dikirim: bila mitra membatalkan dan order diambil mitra
--     lain, mitra baru tidak bisa membaca percakapan sebelumnya.
create table public.messages (
  id         uuid primary key default gen_random_uuid(),
  order_id   uuid not null references public.orders (id) on delete cascade,
  partner_id uuid not null references public.profiles (id),
  sender_id  uuid not null references public.profiles (id),
  body       text check (char_length(body) between 1 and 500),
  photo_path text,
  created_at timestamptz not null default now(),
  read_at    timestamptz,
  constraint messages_ada_isi check (body is not null or photo_path is not null)
);

create index messages_order_idx on public.messages (order_id, created_at);
create index messages_belum_dibaca_idx on public.messages (order_id) where read_at is null;


-- -----------------------------------------------------------------------------
-- 3. Fungsi bantu (dipakai policy RLS & RPC)
-- -----------------------------------------------------------------------------
-- security definer = berjalan dengan hak pemilik fungsi, jadi bisa membaca
-- profiles tanpa terhalang RLS (mencegah policy saling memanggil tanpa akhir).
-- set search_path = '' = wajib menulis nama skema lengkap (praktik aman Supabase).

create function public.is_admin()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create function public.is_verified_partner()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'partner' and verification_status = 'verified'
  );
$$;

-- Apakah pengguna yang login adalah pelanggan atau mitra pada order ini?
create function public.is_order_participant(p_order_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.orders
    where id = p_order_id and auth.uid() in (customer_id, partner_id)
  );
$$;

-- Apakah pengguna yang login berbagi order dengan profil ini? Dipakai agar
-- pelanggan bisa melihat nama dan nomor HP mitranya dan sebaliknya: selama
-- order berjalan dan sampai 7 hari sesudahnya (mis. barang tertinggal).
create function public.shares_order_with(p_profile_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.orders
    where ((customer_id = auth.uid() and partner_id = p_profile_id)
           or (partner_id = auth.uid() and customer_id = p_profile_id))
      and case
            when status in ('accepted', 'on_the_way', 'in_progress') then true
            when status = 'searching' then search_expires_at > now()
            else coalesce(completed_at, updated_at) > now() - interval '7 days'
          end
  );
$$;

-- Jarak garis lurus dua titik (km), rumus Haversine. Sama dengan haversineKm()
-- di lib/core/geo.dart.
create function public.haversine_km(lat1 double precision, lng1 double precision,
                                    lat2 double precision, lng2 double precision)
returns double precision
language sql immutable set search_path = ''
as $$
  select 2 * 6371 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2)
    + cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2)
  ));
$$;

-- Apakah mitra yang login boleh melihat order 'searching' tanpa mitra ini?
-- Syarat: verified, sedang online, tipenya cocok (derek hanya untuk mitra
-- towing; darurat untuk montir & bengkel), menangani jenis kendaraannya, dan
-- lokasi jemputnya di dalam radius layanan dari posisi terakhir mitra.
create function public.can_see_open_order(
  p_service_type public.service_type,
  p_package_id   uuid,
  p_lat          double precision,
  p_lng          double precision
)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.partner_presence pp on pp.partner_id = p.id
    join public.service_catalog c on c.id = p_package_id
    where p.id = auth.uid()
      and p.role = 'partner'
      and p.verification_status = 'verified'
      and p.is_online
      and case p_service_type
            when 'towing'    then p.partner_type = 'towing'
            when 'emergency' then p.partner_type in ('montir', 'bengkel')
            else false   -- servis berkala selalu ditujukan ke mitra tertentu
          end
      and c.vehicle_type = any (p.vehicle_types)
      and public.haversine_km(p_lat, p_lng, pp.lat, pp.lng) * 1.3 <= p.service_radius_km
  );
$$;

-- Batas harga final tanpa persetujuan pelanggan: 1,5 × estimasi, atau estimasi
-- + Rp50.000 bila itu lebih besar. Sama dengan batasHargaFinal() di
-- lib/core/estimasi.dart.
create function public.price_limit(p_estimate integer)
returns integer
language sql immutable set search_path = ''
as $$
  select greatest(ceil(p_estimate * 1.5)::integer, p_estimate + 50000);
$$;


-- -----------------------------------------------------------------------------
-- 4. Trigger umum
-- -----------------------------------------------------------------------------

-- Mengisi updated_at otomatis setiap baris berubah.
create function public.set_updated_at()
returns trigger
language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger profiles_set_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger orders_set_updated_at before update on public.orders
  for each row execute function public.set_updated_at();


-- -----------------------------------------------------------------------------
-- 5. Profil: dibuat otomatis & dijaga
-- -----------------------------------------------------------------------------

-- 5.1 Saat akun baru dibuat (Daftar di aplikasi), buat baris profiles dari
--     data yang dikirim aplikasi: full_name, phone, role, partner_type.
--     Peran admin TIDAK BISA dipilih dari aplikasi: selain 'partner', semua
--     dianggap 'customer'.
create function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  meta    jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role  public.user_role;
  v_tipe  public.partner_type;
  v_hp    text := regexp_replace(coalesce(meta ->> 'phone', ''), '[ -]', '', 'g');
begin
  if meta ->> 'role' = 'partner' then
    v_role := 'partner';
    v_tipe := case meta ->> 'partner_type'
                when 'bengkel' then 'bengkel'::public.partner_type
                when 'towing'  then 'towing'::public.partner_type
                else 'montir'::public.partner_type
              end;
  else
    v_role := 'customer';
  end if;

  insert into public.profiles (id, full_name, phone, role, partner_type, verification_status,
                               consent_version, consent_at)
  values (
    new.id,
    left(trim(coalesce(meta ->> 'full_name', '')), 100),
    case when v_hp ~ '^(08|\+628)[0-9]{8,12}$' then v_hp end,
    v_role,
    v_tipe,
    case when v_role = 'partner' then 'draft'::public.verification_status end,
    left(meta ->> 'consent_version', 20),
    case when meta ->> 'consent_version' is not null then now() end
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 5.2 Menjaga kolom penting dari perubahan langsung oleh aplikasi.
--     Aturan ini hanya berlaku untuk perubahan dari aplikasi (role database
--     'authenticated'). Fungsi server (security definer) dan SQL Editor
--     berjalan sebagai pemilik database sehingga tidak terhalang.
create function public.guard_profile_update()
returns trigger
language plpgsql set search_path = ''
as $$
begin
  if current_user <> 'authenticated' then
    return new;
  end if;

  if not public.is_admin() then
    if new.role                is distinct from old.role
       or new.partner_type        is distinct from old.partner_type
       or new.verification_status is distinct from old.verification_status
       or new.verified_at         is distinct from old.verified_at
       or new.is_probation        is distinct from old.is_probation
       or new.is_demo             is distinct from old.is_demo
       or new.consent_version     is distinct from old.consent_version
       or new.consent_at          is distinct from old.consent_at
       or new.deleted_at          is distinct from old.deleted_at
       or new.rating_avg          is distinct from old.rating_avg
       or new.rating_count        is distinct from old.rating_count then
      raise exception 'Kolom ini hanya bisa diubah admin.'
        using errcode = '42501';
    end if;
  end if;

  -- Hanya mitra terverifikasi yang boleh online ("Siap Terima Order").
  if new.is_online and not old.is_online
     and not (new.role = 'partner' and new.verification_status = 'verified') then
    raise exception 'Akun mitra belum terverifikasi, belum bisa menerima order.'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

create trigger profiles_guard_update before update on public.profiles
  for each row execute function public.guard_profile_update();


-- -----------------------------------------------------------------------------
-- 6. Order baru: dirapikan sebelum disimpan
-- -----------------------------------------------------------------------------
-- Aplikasi membuat order dengan INSERT biasa. Trigger ini memastikan order
-- baru selalu mulai dari keadaan yang benar, apa pun yang dikirim aplikasi.
-- Jarak dan estimasi biaya dihitung ulang di sini: harga dari aplikasi tidak
-- pernah dipercaya.
create function public.prepare_new_order()
returns trigger
language plpgsql set search_path = ''
as $$
declare
  v_paket public.service_catalog%rowtype;
  v_jarak numeric;
begin
  -- Data contoh dari seed (SQL Editor) boleh langsung berstatus apa pun.
  if current_user <> 'authenticated' then
    if new.search_expires_at is null and new.status = 'searching' then
      new.search_expires_at := now() + case when new.service_type = 'routine'
                                            then interval '2 hours' else interval '3 minutes' end;
    end if;
    return new;
  end if;

  select * into v_paket from public.service_catalog where id = new.package_id and is_active;
  if not found or v_paket.service_type <> new.service_type then
    raise exception 'Paket layanan tidak cocok dengan jenis layanan.' using errcode = '22023';
  end if;

  -- Kendaraan (bila diisi) harus milik pelanggan sendiri.
  if new.vehicle_id is not null and not exists (
    select 1 from public.vehicles where id = new.vehicle_id and user_id = new.customer_id
  ) then
    raise exception 'Kendaraan tidak ditemukan di Garasi kamu.' using errcode = '22023';
  end if;

  if new.pickup_lat is null or new.pickup_lng is null
     or new.pickup_lat not between -90 and 90 or new.pickup_lng not between -180 and 180
     or new.dropoff_lat not between -90 and 90 or new.dropoff_lng not between -180 and 180 then
    raise exception 'Lokasi pesanan tidak valid. Pilih ulang titiknya di peta.' using errcode = '22023';
  end if;
  if new.issue_photo_path is not null and new.issue_photo_path not like new.id::text || '/issue-%' then
    raise exception 'Foto tidak valid.' using errcode = '22023';
  end if;
  new.pickup_address    := left(new.pickup_address, 300);
  new.dropoff_address   := left(new.dropoff_address, 300);
  new.issue_category    := left(new.issue_category, 100);
  new.issue_description := left(new.issue_description, 500);
  new.created_at        := now();
  new.updated_at        := now();

  -- Derek hasil eskalasi hanya dari order sendiri yang dereknya disetujui.
  if new.escalated_from_order_id is not null
     and (new.service_type <> 'towing' or not exists (
       select 1 from public.orders
       where id = new.escalated_from_order_id and customer_id = new.customer_id
         and needs_towing and towing_answered_at is not null
     )) then
    raise exception 'Order asal derek tidak cocok.' using errcode = '22023';
  end if;

  -- Servis berkala ditujukan ke mitra pilihan; darurat & derek dicari terbuka.
  if new.service_type = 'routine' then
    if new.partner_id is null or not exists (
      select 1 from public.profiles
      where id = new.partner_id and role = 'partner'
        and verification_status = 'verified' and partner_type <> 'towing'
    ) then
      raise exception 'Pilih mitra terverifikasi untuk Servis Berkala.' using errcode = '22023';
    end if;
    if new.scheduled_at is null or new.scheduled_at <= now()
       or new.scheduled_at > now() + interval '31 days' then
      raise exception 'Jadwal servis harus setelah sekarang, paling lama 31 hari ke depan.'
        using errcode = '22023';
    end if;
  else
    new.partner_id   := null;
    new.scheduled_at := null;

    -- Satu Darurat/Derek berjalan per pelanggan. Derek hasil eskalasi boleh
    -- dipesan selagi order montir asalnya belum ditutup. Kunci di bawah
    -- mencegah dua pesanan yang dikirim bersamaan sama-sama lolos.
    perform pg_advisory_xact_lock(hashtextextended(new.customer_id::text, 0));
    if exists (
      select 1 from public.orders
      where customer_id = new.customer_id and service_type <> 'routine'
        and id is distinct from new.escalated_from_order_id
        and (status in ('accepted', 'on_the_way', 'in_progress')
             or (status = 'searching' and search_expires_at > now()))
    ) then
      raise exception 'Kamu masih punya pesanan yang berjalan. Selesaikan atau batalkan dulu.'
        using errcode = '22023';
    end if;
  end if;

  -- Jarak dan estimasi (rumus sama dengan lib/core/estimasi.dart).
  if new.service_type = 'towing' then
    if new.dropoff_lat is null or new.dropoff_lng is null then
      raise exception 'Pilih tujuan derek.' using errcode = '22023';
    end if;
    new.distance_km := round((public.haversine_km(new.pickup_lat, new.pickup_lng,
                                                  new.dropoff_lat, new.dropoff_lng) * 1.3)::numeric, 1);
    if new.distance_km > 300 then
      raise exception 'Tujuan derek terlalu jauh, maksimal 300 km.' using errcode = '22023';
    end if;
    new.estimated_price := v_paket.base_price + round(new.distance_km * v_paket.price_per_km)::integer;
  else
    -- Jarak mitra (terdekat, atau yang dipilih) menurut server. Angka aplikasi
    -- tetap dipakai bila selisihnya wajar, karena mitra bisa bergeser sejak
    -- estimasi ditampilkan; pelanggan membayar angka yang ia lihat.
    v_jarak := public.partner_distance_km(new.pickup_lat, new.pickup_lng, new.package_id, new.partner_id);
    new.distance_km := case
      when v_jarak is null then least(greatest(new.distance_km, 0), 20)
      when abs(new.distance_km - v_jarak) <= 1 then greatest(new.distance_km, 0)
      else v_jarak
    end;
    new.estimated_price := v_paket.base_price
      + case when new.service_type = 'routine' then 10000   -- biaya kunjungan
             else v_paket.price_per_km * ceil(coalesce(new.distance_km, 0))::integer end;
  end if;

  new.status            := 'searching';
  new.search_expires_at := now() + case when new.service_type = 'routine'
                                        then interval '2 hours' else interval '3 minutes' end;
  new.final_price       := null;
  new.platform_fee      := null;
  new.partner_earning   := null;
  new.proof_photo_path  := null;
  -- Metode bayar dipilih saat memesan. Digital: sebesar estimasi langsung
  -- ditahan (simulasi). Tunai: diserahkan ke mitra setelah selesai.
  new.payment_method    := coalesce(new.payment_method, 'cash');
  if new.payment_method = 'digital' then
    new.payment_status  := 'held';
    new.held_amount     := new.estimated_price;
  else
    new.payment_status  := 'unpaid';
    new.held_amount     := null;
  end if;
  new.cancel_reason     := null;
  new.cancel_note       := null;
  new.cancelled_by      := null;
  new.needs_towing       := false;
  new.towing_reason      := null;
  new.towing_lat         := null;
  new.towing_lng         := null;
  new.towing_address     := null;
  new.towing_answered_at := null;
  new.proposed_price     := null;
  new.price_reason       := null;
  new.price_status       := null;
  new.accepted_at       := null;
  new.completed_at      := null;
  return new;
end;
$$;

create trigger orders_prepare_insert before insert on public.orders
  for each row execute function public.prepare_new_order();

-- Nama kedua pihak dicatat begitu ada mitranya, dan dikosongkan lagi bila mitra
-- melepas order: mitra lain yang melihat order terbuka tidak tahu nama pelanggan.
-- Trigger berjalan menurut abjad namanya, jadi yang ini setelah orders_prepare_insert.
create function public.fill_order_names()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  new.customer_name := null;
  new.partner_name  := null;
  if new.partner_id is not null then
    select full_name into new.customer_name from public.profiles where id = new.customer_id;
    select full_name into new.partner_name  from public.profiles where id = new.partner_id;
  end if;
  return new;
end;
$$;

create trigger orders_tulis_nama before insert or update of partner_id on public.orders
  for each row execute function public.fill_order_names();


-- -----------------------------------------------------------------------------
-- 7. RPC: semua perubahan status order
-- -----------------------------------------------------------------------------
-- Dipanggil dari aplikasi dengan supabase.rpc('nama_fungsi', params: {...}).
-- Pesan error ditulis dalam Bahasa Indonesia supaya bisa langsung ditampilkan.

-- 7.1 Mitra menerima order. Atomik: bila dua mitra menekan "Terima" hampir
--     bersamaan, UPDATE kedua menunggu yang pertama selesai lalu tidak
--     menemukan order 'searching' lagi, jadi hanya satu yang menang.
create function public.accept_order(p_order_id uuid)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_mitra    public.profiles%rowtype;
  v_order    public.orders%rowtype;
  v_ringan   boolean;
  v_hari_ini integer;
begin
  -- Baris profil dikunci supaya dua "Terima" beruntun dari mitra yang sama
  -- tidak lolos bersamaan dari pengecekan order berjalan di bawah.
  select * into v_mitra from public.profiles where id = auth.uid() for no key update;
  if not found or v_mitra.role <> 'partner' or v_mitra.verification_status <> 'verified' then
    raise exception 'Akun mitra belum terverifikasi.' using errcode = '42501';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if not found then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;

  -- Tipe mitra harus cocok dengan jenis layanan.
  if (v_order.service_type = 'towing') <> (v_mitra.partner_type = 'towing') then
    raise exception 'Order ini bukan untuk tipe mitra kamu.' using errcode = '42501';
  end if;

  -- Darurat & Derek: jenis kendaraan cocok dan masih di sekitar mitra. Diberi
  -- kelonggaran 1 km karena mitra bisa bergeser sejak kartunya tampil.
  if v_order.service_type <> 'routine' then
    if not exists (select 1 from public.service_catalog
                   where id = v_order.package_id and vehicle_type = any (v_mitra.vehicle_types)) then
      raise exception 'Kamu tidak menangani jenis kendaraan ini.' using errcode = '42501';
    end if;
    if not exists (select 1 from public.partner_presence pp
                   where pp.partner_id = v_mitra.id
                     and public.haversine_km(v_order.pickup_lat, v_order.pickup_lng, pp.lat, pp.lng) * 1.3
                         <= v_mitra.service_radius_km + 1) then
      raise exception 'Order ini di luar radius layananmu.' using errcode = '42501';
    end if;
  end if;

  -- Satu order langsung (Darurat/Derek) pada satu waktu. Servis Berkala yang
  -- baru terjadwal tidak dihitung, dan menerima jadwal servis selalu boleh.
  if v_order.service_type <> 'routine' and exists (
    select 1 from public.orders
    where partner_id = auth.uid()
      and (status in ('on_the_way', 'in_progress')
           or (status = 'accepted' and service_type <> 'routine'))
  ) then
    raise exception 'Selesaikan dulu order yang sedang kamu tangani.' using errcode = '22023';
  end if;

  -- Masa percobaan: maksimal 3 order per hari, dan hanya layanan ringan.
  -- Derek tidak punya layanan ringan, jadi hanya terkena batas per hari.
  if v_mitra.is_probation then
    select is_light into v_ringan from public.service_catalog where id = v_order.package_id;
    if v_mitra.partner_type <> 'towing' and not coalesce(v_ringan, false) then
      raise exception 'Selama masa percobaan kamu hanya bisa menerima layanan ringan.'
        using errcode = '42501';
    end if;

    select count(*) into v_hari_ini from public.orders
    where partner_id = auth.uid()
      and accepted_at >= date_trunc('day', now() at time zone 'Asia/Jakarta') at time zone 'Asia/Jakarta';
    if v_hari_ini >= 3 then
      raise exception 'Batas 3 order per hari selama masa percobaan sudah tercapai.'
        using errcode = '42501';
    end if;
  end if;

  update public.orders
  set partner_id  = auth.uid(),
      status      = 'accepted',
      accepted_at = now()
  where id = p_order_id
    and status = 'searching'
    and (partner_id is null or partner_id = auth.uid())
    and search_expires_at > now()
  returning * into v_order;

  if not found then
    raise exception 'Order sudah diambil mitra lain.' using errcode = 'P0001';
  end if;
  return v_order;
end;
$$;

-- 7.2 Mitra memajukan status order: accepted → on_the_way → in_progress → completed.
--     Saat 'completed' wajib ada foto bukti & harga final; potongan aplikasi
--     10% dihitung di sini. Servis berkala wajib odometer.
--     Pembayaran ikut selesai di sini: Tunai diterima mitra, dana digital yang
--     ditahan diteruskan ke mitra. Bila harga final lebih besar dari dana yang
--     ditahan, status tetap 'held' sampai pelanggan membayar kekurangannya.
create function public.update_order_status(
  p_order_id         uuid,
  p_new_status       public.order_status,
  p_final_price      integer default null,
  p_proof_photo_path text    default null,
  p_odometer_km      integer default null
)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
  v_harga integer;
  v_boleh boolean;
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found or v_order.partner_id is distinct from auth.uid() then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;

  v_boleh := (v_order.status = 'accepted'    and p_new_status = 'on_the_way')
          or (v_order.status = 'on_the_way'  and p_new_status = 'in_progress')
          or (v_order.status = 'in_progress' and p_new_status = 'completed');
  if not v_boleh then
    raise exception 'Status tidak bisa diubah dari % ke %.', v_order.status, p_new_status
      using errcode = '22023';
  end if;

  if p_new_status <> 'completed' then
    update public.orders set status = p_new_status where id = p_order_id
    returning * into v_order;
    return v_order;
  end if;

  -- Selesai.
  if v_order.needs_towing and v_order.towing_answered_at is null then
    raise exception 'Tunggu jawaban pelanggan soal derek dulu.' using errcode = '22023';
  end if;
  if v_order.price_status = 'pending' then
    raise exception 'Tunggu jawaban pelanggan soal harga dulu.' using errcode = '22023';
  end if;
  if coalesce(p_proof_photo_path, '') = '' then
    raise exception 'Foto bukti pekerjaan wajib diunggah.' using errcode = '22023';
  end if;
  -- Fotonya harus benar-benar sudah terunggah di folder order ini.
  if p_proof_photo_path not like p_order_id::text || '/proof-%'
     or not exists (select 1 from storage.objects
                    where bucket_id = 'order-photos' and name = p_proof_photo_path) then
    raise exception 'Foto bukti belum terunggah. Ambil fotonya lagi.' using errcode = '22023';
  end if;
  if v_order.service_type = 'routine' and not v_order.needs_towing and p_odometer_km is null then
    raise exception 'Isi odometer (km) untuk Servis Berkala.' using errcode = '22023';
  end if;
  if p_odometer_km not between 0 and 2000000 then
    raise exception 'Odometer tidak masuk akal. Periksa lagi angkanya.' using errcode = '22023';
  end if;

  if v_order.needs_towing then
    -- Order montir yang dieskalasi ke derek: harga = biaya diagnosa
    -- (Rp25.000 + Rp3.000 × jarak dibulatkan ke atas).
    v_harga := 25000 + 3000 * ceil(coalesce(v_order.distance_km, 0))::integer;
  else
    if p_final_price is null or p_final_price <= 0 then
      raise exception 'Isi harga final.' using errcode = '22023';
    end if;
    if p_final_price >= 100000000 then
      raise exception 'Harga final terlalu besar. Periksa lagi angkanya.' using errcode = '22023';
    end if;
    -- Jauh di atas estimasi: hanya sampai harga yang disetujui pelanggan.
    if p_final_price > public.price_limit(v_order.estimated_price)
       and not (v_order.price_status is not distinct from 'approved'
                and p_final_price <= v_order.proposed_price) then
      raise exception 'Harga final jauh di atas estimasi. Minta persetujuan pelanggan dulu.'
        using errcode = '22023';
    end if;
    v_harga := p_final_price;
  end if;

  update public.orders
  set status           = 'completed',
      final_price      = v_harga,
      platform_fee     = round(v_harga * 0.10),
      partner_earning  = v_harga - round(v_harga * 0.10)::integer,
      proof_photo_path = p_proof_photo_path,
      odometer_km      = coalesce(p_odometer_km, odometer_km),
      payment_status   = case
                           when payment_method = 'cash' then 'paid'
                           when payment_status = 'held' and held_amount >= v_harga then 'paid'
                           else payment_status
                         end,
      completed_at     = now()
  where id = p_order_id
  returning * into v_order;

  -- Posisi mitra tidak dibutuhkan lagi.
  delete from public.partner_locations where order_id = p_order_id;
  return v_order;
end;
$$;

-- 7.2b Eskalasi ke derek: mitra menyarankan, pelanggan menjawab.
create function public.request_towing(
  p_order_id uuid,
  p_reason   text,
  p_lat      double precision,
  p_lng      double precision,
  p_address  text default null
)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order  public.orders%rowtype;
  v_alasan text := left(nullif(trim(coalesce(p_reason, '')), ''), 200);
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found or v_order.partner_id is distinct from auth.uid() then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v_order.status <> 'in_progress' or v_order.service_type = 'towing' then
    raise exception 'Derek hanya bisa disarankan saat kendaraan sedang dikerjakan.'
      using errcode = '22023';
  end if;
  if v_order.needs_towing then
    raise exception 'Derek sudah disarankan untuk order ini.' using errcode = '22023';
  end if;
  if v_order.price_status = 'pending' then
    raise exception 'Tunggu jawaban pelanggan soal harga dulu.' using errcode = '22023';
  end if;
  if v_alasan is null then
    raise exception 'Pilih alasan kendaraan perlu diderek.' using errcode = '22023';
  end if;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'Pilih tujuan derek.' using errcode = '22023';
  end if;

  update public.orders
  set needs_towing       = true,
      towing_reason      = v_alasan,
      towing_lat         = p_lat,
      towing_lng         = p_lng,
      towing_address     = left(nullif(trim(coalesce(p_address, '')), ''), 300),
      towing_answered_at = null
  where id = p_order_id
  returning * into v_order;
  return v_order;
end;
$$;

--      Pelanggan: setuju atau menolak. Mitra: hanya menarik sarannya kembali
--      (p_agree = false) selama belum dijawab.
create function public.respond_towing(p_order_id uuid, p_agree boolean)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order     public.orders%rowtype;
  v_pelanggan boolean;
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found
     or (v_order.customer_id <> auth.uid() and v_order.partner_id is distinct from auth.uid()) then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;
  v_pelanggan := v_order.customer_id = auth.uid();

  if p_agree is null or (p_agree and not v_pelanggan) then
    raise exception 'Hanya pelanggan yang bisa menyetujui derek.' using errcode = '42501';
  end if;
  if v_order.status <> 'in_progress' or not v_order.needs_towing
     or v_order.towing_answered_at is not null then
    raise exception 'Saran derek ini sudah tidak berlaku.' using errcode = '22023';
  end if;

  update public.orders
  set needs_towing       = p_agree,
      towing_answered_at = case when v_pelanggan then now() end
  where id = p_order_id
  returning * into v_order;
  return v_order;
end;
$$;

-- 7.2c Harga final jauh di atas estimasi: mitra mengajukan harga beserta
--      alasannya, pelanggan menjawab. Bila ditolak, mitra bisa menutup order
--      dengan harga sampai price_limit atau mengajukan harga lain.
create function public.propose_price(p_order_id uuid, p_price integer, p_reason text)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order  public.orders%rowtype;
  v_alasan text := left(nullif(trim(coalesce(p_reason, '')), ''), 200);
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found or v_order.partner_id is distinct from auth.uid() then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v_order.status <> 'in_progress' or v_order.needs_towing then
    raise exception 'Harga hanya bisa diajukan saat kendaraan sedang dikerjakan.'
      using errcode = '22023';
  end if;
  if v_order.price_status = 'pending' then
    raise exception 'Harga sudah diajukan. Tunggu jawaban pelanggan.' using errcode = '22023';
  end if;
  if p_price is null or p_price <= 0 then
    raise exception 'Isi harga final.' using errcode = '22023';
  end if;
  if p_price >= 100000000 then
    raise exception 'Harga final terlalu besar. Periksa lagi angkanya.' using errcode = '22023';
  end if;
  if p_price <= public.price_limit(v_order.estimated_price) then
    raise exception 'Harga ini tidak perlu persetujuan. Langsung selesaikan pekerjaannya.'
      using errcode = '22023';
  end if;
  if v_alasan is null then
    raise exception 'Tulis alasan harganya naik.' using errcode = '22023';
  end if;

  update public.orders
  set proposed_price = p_price, price_reason = v_alasan, price_status = 'pending'
  where id = p_order_id
  returning * into v_order;
  return v_order;
end;
$$;

--      Pelanggan: setuju atau menolak. Mitra: hanya menarik ajuannya kembali
--      (p_agree = false) selama belum dijawab.
create function public.respond_price(p_order_id uuid, p_agree boolean)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order     public.orders%rowtype;
  v_pelanggan boolean;
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found
     or (v_order.customer_id <> auth.uid() and v_order.partner_id is distinct from auth.uid()) then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;
  v_pelanggan := v_order.customer_id = auth.uid();

  if p_agree is null or (p_agree and not v_pelanggan) then
    raise exception 'Hanya pelanggan yang bisa menyetujui harga.' using errcode = '42501';
  end if;
  if v_order.status <> 'in_progress' or v_order.price_status is distinct from 'pending' then
    raise exception 'Ajuan harga ini sudah tidak berlaku.' using errcode = '22023';
  end if;

  update public.orders
  set price_status   = case when p_agree then 'approved' when v_pelanggan then 'rejected' end,
      proposed_price = case when v_pelanggan then proposed_price end,
      price_reason   = case when v_pelanggan then price_reason end
  where id = p_order_id
  returning * into v_order;
  return v_order;
end;
$$;

-- 7.3 Membatalkan order.
--     Pelanggan: boleh selama belum 'in_progress'. Bila waktu mencari sudah
--       habis, alasan otomatis 'no_partner'; selain itu wajib menulis alasan.
--     Mitra (sebelum 'in_progress', wajib alasan):
--       - darurat/derek → order kembali 'searching' untuk mitra lain (3 menit lagi);
--       - servis berkala → 'cancelled' dengan alasan 'partner_declined'.
--         Ini juga cara mitra pilihan MENOLAK order servis berkala.
--     Order yang batal mengembalikan dana digital yang ditahan; order yang
--     dicarikan mitra lain tetap menahannya.
create function public.cancel_order(p_order_id uuid, p_note text default null)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
  v_note  text := left(nullif(trim(coalesce(p_note, '')), ''), 300);
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found or auth.uid() is null
     or auth.uid() not in (v_order.customer_id, coalesce(v_order.partner_id, v_order.customer_id)) then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;

  if v_order.status not in ('searching', 'accepted', 'on_the_way') then
    raise exception 'Order yang sudah dikerjakan atau selesai tidak bisa dibatalkan.'
      using errcode = '22023';
  end if;

  -- Pelanggan membatalkan.
  if auth.uid() = v_order.customer_id then
    if v_order.status = 'searching' and v_order.search_expires_at <= now() then
      update public.orders
      set status = 'cancelled', cancel_reason = 'no_partner', cancel_note = v_note,
          payment_status = case when payment_status = 'held' then 'refunded' else payment_status end,
          cancelled_by = auth.uid()
      where id = p_order_id returning * into v_order;
    else
      if v_note is null then
        raise exception 'Tulis alasan pembatalan.' using errcode = '22023';
      end if;
      update public.orders
      set status = 'cancelled', cancel_reason = 'customer', cancel_note = v_note,
          payment_status = case when payment_status = 'held' then 'refunded' else payment_status end,
          cancelled_by = auth.uid()
      where id = p_order_id returning * into v_order;
    end if;
    delete from public.partner_locations where order_id = p_order_id;
    return v_order;
  end if;

  -- Mitra membatalkan / menolak.
  if v_note is null then
    raise exception 'Tulis alasan pembatalan.' using errcode = '22023';
  end if;

  if v_order.service_type = 'routine' then
    update public.orders
    set status = 'cancelled', cancel_reason = 'partner_declined', cancel_note = v_note,
        payment_status = case when payment_status = 'held' then 'refunded' else payment_status end,
        cancelled_by = auth.uid()
    where id = p_order_id returning * into v_order;
  else
    if v_order.status = 'searching' then
      raise exception 'Order ini belum kamu terima.' using errcode = '22023';
    end if;
    update public.orders
    set status = 'searching', partner_id = null, accepted_at = null,
        search_expires_at = now() + interval '3 minutes'
    where id = p_order_id returning * into v_order;
  end if;

  delete from public.partner_locations where order_id = p_order_id;
  return v_order;
end;
$$;

-- 7.4 Pelunasan (simulasi) order selesai yang belum lunas: kekurangan dana
--     digital (harga final > dana ditahan), atau order lama tanpa metode bayar.
create function public.pay_order(p_order_id uuid, p_method public.payment_method)
returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
begin
  update public.orders
  set payment_method = case when payment_status = 'held' then payment_method else p_method end,
      payment_status = 'paid'
  where id = p_order_id
    and customer_id = auth.uid()
    and status = 'completed'
    and payment_status in ('unpaid', 'held')
  returning * into v_order;

  if not found then
    raise exception 'Order tidak bisa dibayar.' using errcode = '22023';
  end if;
  return v_order;
end;
$$;

-- 7.5 Chat per order. Hanya pelanggan dan mitra order itu, dan hanya selama
--     order ditangani. p_id dibuat aplikasi: mengirim ulang pesan yang sama
--     (mis. setelah koneksi putus) tidak membuat pesan ganda.
create function public.send_message(
  p_id         uuid,
  p_order_id   uuid,
  p_body       text,
  p_photo_path text default null
)
returns public.messages
language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
  v_pesan public.messages%rowtype;
  v_isi   text := nullif(trim(coalesce(p_body, '')), '');
  v_foto  text := nullif(trim(coalesce(p_photo_path, '')), '');
begin
  select * into v_order from public.orders where id = p_order_id for share;
  if not found or auth.uid() is null
     or (v_order.customer_id <> auth.uid() and v_order.partner_id is distinct from auth.uid()) then
    raise exception 'Order tidak ditemukan.' using errcode = 'P0002';
  end if;

  select * into v_pesan from public.messages
  where id = p_id and order_id = p_order_id and sender_id = auth.uid();
  if found then
    return v_pesan;
  end if;

  if v_order.partner_id is null
     or v_order.status not in ('accepted', 'on_the_way', 'in_progress') then
    raise exception 'Chat hanya bisa dipakai selama pesanan ditangani mitra.' using errcode = '22023';
  end if;
  if v_isi is null and v_foto is null then
    raise exception 'Tulis pesan dulu.' using errcode = '22023';
  end if;
  if char_length(v_isi) > 500 then
    raise exception 'Pesan maksimal 500 karakter.' using errcode = '22023';
  end if;
  if v_foto is not null and v_foto not like p_order_id::text || '/chat-%' then
    raise exception 'Foto tidak valid.' using errcode = '22023';
  end if;

  insert into public.messages (id, order_id, partner_id, sender_id, body, photo_path)
  values (coalesce(p_id, gen_random_uuid()), p_order_id, v_order.partner_id, auth.uid(), v_isi, v_foto)
  returning * into v_pesan;
  return v_pesan;
end;
$$;

--      Menandai pesan dari lawan bicara sudah dibaca. Mitra hanya menandai
--      percakapannya sendiri.
create function public.mark_messages_read(p_order_id uuid)
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  v_jumlah integer;
begin
  update public.messages m
  set read_at = now()
  from public.orders o
  where o.id = p_order_id and m.order_id = o.id
    and m.read_at is null and m.sender_id <> auth.uid()
    and (o.customer_id = auth.uid()
         or (o.partner_id = auth.uid() and m.partner_id = auth.uid()));
  get diagnostics v_jumlah = row_count;
  return v_jumlah;
end;
$$;


-- -----------------------------------------------------------------------------
-- 8. RPC: pencarian mitra & alat demo
-- -----------------------------------------------------------------------------

-- 8.1 Mitra terdekat untuk layar Pilih Mitra (Servis Berkala). Hanya
--     mengembalikan jarak, BUKAN koordinat mitra (UU PDP: data minimal).
--     Mitra yang posisinya lebih lama dari 15 menit dianggap sudah menutup
--     aplikasi (posisi dikirim tiap 30 detik). Mitra contoh dikecualikan:
--     posisinya hanya diperbarui oleh alat demo.
create function public.nearby_partners(
  p_lat          double precision,
  p_lng          double precision,
  p_vehicle_type public.vehicle_type,
  p_catalog_id   uuid default null
)
returns table (
  id           uuid,
  full_name    text,
  avatar_url   text,
  partner_type public.partner_type,
  rating_avg   numeric,
  rating_count integer,
  distance_km  numeric
)
language sql stable security definer set search_path = ''
as $$
  select p.id, p.full_name, p.avatar_url, p.partner_type, p.rating_avg, p.rating_count,
         round((public.haversine_km(p_lat, p_lng, pp.lat, pp.lng) * 1.3)::numeric, 1) as distance_km
  from public.profiles p
  join public.partner_presence pp on pp.partner_id = p.id
  where auth.uid() is not null
    and p.role = 'partner'
    and p.verification_status = 'verified'
    and p.is_online
    and (p.is_demo or pp.updated_at > now() - interval '15 minutes')
    and p.partner_type <> 'towing'
    and p_vehicle_type = any (p.vehicle_types)
    and (p_catalog_id is null or exists (
          select 1 from public.partner_services ps
          where ps.partner_id = p.id and ps.catalog_id = p_catalog_id))
    and public.haversine_km(p_lat, p_lng, pp.lat, pp.lng) * 1.3 <= p.service_radius_km
  order by distance_km, p.rating_avg desc;
$$;

-- Jarak mitra terdekat yang cocok untuk paket ini, atau mitra tertentu. Dipakai
-- prepare_new_order untuk menghitung estimasi. Null = tidak ada mitra.
create function public.partner_distance_km(
  p_lat        double precision,
  p_lng        double precision,
  p_package_id uuid,
  p_partner_id uuid default null
)
returns numeric
language sql stable security definer set search_path = ''
as $$
  select min(n.distance_km)
  from public.service_catalog c
  cross join lateral public.nearby_partners(p_lat, p_lng, c.vehicle_type, c.id) n
  where c.id = p_package_id and (p_partner_id is null or n.id = p_partner_id);
$$;

-- 8.2 Alat demo: memindahkan semua mitra contoh (is_demo) dan dealer ke sebaran
--     acak 0,5–3 km dari posisi pemanggil, supaya demo bisa di mana saja.
--     Hanya untuk akun demo. Mengembalikan jumlah mitra yang dipindah.
create function public.demo_place_near_me(p_lat double precision, p_lng double precision)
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
-- 9. Rating: diperbarui otomatis setelah ulasan masuk
-- -----------------------------------------------------------------------------
-- Juga mengakhiri masa percobaan: bila mitra sudah menyelesaikan ≥ 10 order
-- dan rating rata-rata ≥ 4,0, is_probation menjadi false.
create function public.on_review_insert()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_selesai integer;
begin
  update public.profiles p
  set rating_avg   = s.rata,
      rating_count = s.jumlah
  from (
    select round(avg(rating)::numeric, 2) as rata, count(*)::integer as jumlah
    from public.reviews where partner_id = new.partner_id
  ) s
  where p.id = new.partner_id;

  select count(*) into v_selesai from public.orders
  where partner_id = new.partner_id and status = 'completed';

  update public.profiles
  set is_probation = false
  where id = new.partner_id and is_probation and v_selesai >= 10 and rating_avg >= 4.0;

  return new;
end;
$$;

create trigger reviews_after_insert after insert on public.reviews
  for each row execute function public.on_review_insert();


-- -----------------------------------------------------------------------------
-- 10. Row Level Security (RLS)
-- -----------------------------------------------------------------------------
-- Dengan RLS aktif, baris yang tidak cocok dengan policy mana pun tidak
-- terlihat dan tidak bisa diubah. Tidak ada policy = tidak ada akses.

alter table public.profiles          enable row level security;
alter table public.vehicles          enable row level security;
alter table public.service_catalog   enable row level security;
alter table public.orders            enable row level security;
alter table public.partner_services  enable row level security;
alter table public.partner_presence  enable row level security;
alter table public.partner_locations enable row level security;
alter table public.reviews           enable row level security;
alter table public.messages          enable row level security;

-- profiles --------------------------------------------------------------------
-- Profil mitra lain untuk layar Pilih Mitra diambil lewat RPC nearby_partners,
-- jadi nomor HP mitra tidak terbuka untuk semua pengguna.
create policy "profil: baca diri sendiri, lawan order, atau admin"
  on public.profiles for select to authenticated
  using (id = auth.uid() or public.shares_order_with(id) or public.is_admin());

create policy "profil: ubah diri sendiri atau admin"
  on public.profiles for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

-- vehicles --------------------------------------------------------------------
create policy "kendaraan: pemilik kelola sendiri"
  on public.vehicles for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "kendaraan: mitra lihat kendaraan pada ordernya, admin semua"
  on public.vehicles for select to authenticated
  using (
    public.is_admin()
    or exists (select 1 from public.orders o
               where o.vehicle_id = vehicles.id and o.partner_id = auth.uid())
  );

-- service_catalog -------------------------------------------------------------
create policy "katalog: semua pengguna login boleh baca"
  on public.service_catalog for select to authenticated
  using (true);

create policy "katalog: admin kelola"
  on public.service_catalog for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- orders ----------------------------------------------------------------------
-- Tidak ada policy UPDATE/DELETE: perubahan hanya lewat RPC di bagian 7.
create policy "order: pelanggan membuat order sendiri"
  on public.orders for insert to authenticated
  with check (
    customer_id = auth.uid()
    and exists (select 1 from public.profiles where id = auth.uid() and role = 'customer')
  );

create policy "order: pihak terkait, order terbuka yang cocok, atau admin"
  on public.orders for select to authenticated
  using (
    customer_id = auth.uid()
    or partner_id = auth.uid()
    or (status = 'searching' and partner_id is null and search_expires_at > now()
        and public.can_see_open_order(service_type, package_id, pickup_lat, pickup_lng))
    or public.is_admin()
  );

-- partner_services ------------------------------------------------------------
create policy "layanan mitra: semua pengguna login boleh baca"
  on public.partner_services for select to authenticated
  using (true);

create policy "layanan mitra: mitra kelola miliknya"
  on public.partner_services for all to authenticated
  using (partner_id = auth.uid())
  with check (partner_id = auth.uid()
              and exists (select 1 from public.profiles where id = auth.uid() and role = 'partner'));

-- partner_presence (privat) ---------------------------------------------------
create policy "posisi mitra: mitra baca miliknya, admin semua"
  on public.partner_presence for select to authenticated
  using (partner_id = auth.uid() or public.is_admin());

create policy "posisi mitra: mitra terverifikasi menulis miliknya"
  on public.partner_presence for insert to authenticated
  with check (partner_id = auth.uid() and public.is_verified_partner());

create policy "posisi mitra: mitra terverifikasi memperbarui miliknya"
  on public.partner_presence for update to authenticated
  using (partner_id = auth.uid())
  with check (partner_id = auth.uid() and public.is_verified_partner());

create policy "posisi mitra: mitra menghapus miliknya"
  on public.partner_presence for delete to authenticated
  using (partner_id = auth.uid());

-- partner_locations -----------------------------------------------------------
create policy "lokasi order: pihak terkait atau admin boleh baca"
  on public.partner_locations for select to authenticated
  using (public.is_order_participant(order_id) or public.is_admin());

create policy "lokasi order: mitra mengirim posisi untuk order aktifnya"
  on public.partner_locations for insert to authenticated
  with check (
    partner_id = auth.uid()
    and exists (select 1 from public.orders o
                where o.id = order_id and o.partner_id = auth.uid()
                  and o.status in ('accepted', 'on_the_way', 'in_progress'))
  );

create policy "lokasi order: mitra memperbarui posisi untuk order aktifnya"
  on public.partner_locations for update to authenticated
  using (partner_id = auth.uid())
  with check (
    partner_id = auth.uid()
    and exists (select 1 from public.orders o
                where o.id = order_id and o.partner_id = auth.uid()
                  and o.status in ('accepted', 'on_the_way', 'in_progress'))
  );

-- reviews ---------------------------------------------------------------------
create policy "ulasan: pelanggan memberi satu ulasan untuk order selesainya"
  on public.reviews for insert to authenticated
  with check (
    customer_id = auth.uid()
    and exists (select 1 from public.orders o
                where o.id = order_id and o.customer_id = auth.uid()
                  and o.status = 'completed' and o.partner_id = reviews.partner_id)
  );

create policy "ulasan: pelanggan, mitra terkait, atau admin boleh baca"
  on public.reviews for select to authenticated
  using (customer_id = auth.uid() or partner_id = auth.uid() or public.is_admin());

-- messages --------------------------------------------------------------------
-- Hanya baca. Mengirim dan menandai dibaca lewat RPC di bagian 7.5.
create policy "chat: pelanggan, mitra percakapan itu, atau admin boleh baca"
  on public.messages for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.orders o
      where o.id = order_id
        and (o.customer_id = auth.uid()
             or (o.partner_id = auth.uid() and messages.partner_id = auth.uid())))
  );


-- -----------------------------------------------------------------------------
-- 11. Hak akses tabel dan fungsi
-- -----------------------------------------------------------------------------
-- Proyek Supabase baru bisa dibuat tanpa "Grant API access to new tables
-- automatically", jadi hak akses ditulis eksplisit di sini. Baris mana yang
-- boleh dibaca/diubah tetap ditentukan RLS di atas; aplikasi selalu login,
-- jadi peran anon (belum login) tidak diberi akses tabel sama sekali.

grant usage on schema public to anon, authenticated, service_role;
revoke all on all tables in schema public from anon;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant all on all tables in schema public to service_role;
revoke insert, update, delete, truncate on public.messages from authenticated;

-- Fungsi bantu yang dipanggil kebijakan RLS ikut berjalan sebagai pengguna login.
grant execute on function
  public.is_admin(),
  public.is_verified_partner(),
  public.is_order_participant(uuid),
  public.shares_order_with(uuid),
  public.can_see_open_order(public.service_type, uuid, double precision, double precision),
  public.price_limit(integer),
  public.haversine_km(double precision, double precision, double precision, double precision)
to authenticated, service_role;

-- Secara bawaan Postgres mengizinkan siapa saja menjalankan fungsi. Fungsi RPC
-- hanya untuk pengguna yang sudah login.

revoke execute on function
  public.accept_order(uuid),
  public.update_order_status(uuid, public.order_status, integer, text, integer),
  public.request_towing(uuid, text, double precision, double precision, text),
  public.respond_towing(uuid, boolean),
  public.propose_price(uuid, integer, text),
  public.respond_price(uuid, boolean),
  public.cancel_order(uuid, text),
  public.pay_order(uuid, public.payment_method),
  public.send_message(uuid, uuid, text, text),
  public.mark_messages_read(uuid),
  public.nearby_partners(double precision, double precision, public.vehicle_type, uuid),
  public.partner_distance_km(double precision, double precision, uuid, uuid),
  public.demo_place_near_me(double precision, double precision)
from public, anon;

grant execute on function
  public.accept_order(uuid),
  public.update_order_status(uuid, public.order_status, integer, text, integer),
  public.request_towing(uuid, text, double precision, double precision, text),
  public.respond_towing(uuid, boolean),
  public.propose_price(uuid, integer, text),
  public.respond_price(uuid, boolean),
  public.cancel_order(uuid, text),
  public.pay_order(uuid, public.payment_method),
  public.send_message(uuid, uuid, text, text),
  public.mark_messages_read(uuid),
  public.nearby_partners(double precision, double precision, public.vehicle_type, uuid),
  public.partner_distance_km(double precision, double precision, uuid, uuid),
  public.demo_place_near_me(double precision, double precision)
to authenticated;

-- Fungsi trigger tidak untuk dipanggil langsung.
revoke execute on function
  public.handle_new_user(),
  public.guard_profile_update(),
  public.prepare_new_order(),
  public.fill_order_names(),
  public.on_review_insert(),
  public.set_updated_at()
from public, anon, authenticated;


-- -----------------------------------------------------------------------------
-- 12. Realtime
-- -----------------------------------------------------------------------------
-- Aplikasi mendengarkan perubahan orders (status), partner_locations
-- (posisi mitra), dan messages (chat). Realtime tetap menghormati RLS di atas.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table
      public.orders, public.partner_locations, public.messages;
  end if;
end;
$$;


-- -----------------------------------------------------------------------------
-- 13. Storage (foto)
-- -----------------------------------------------------------------------------
-- avatars      : publik baca, tulis hanya ke folder sendiri  → {user_id}/avatar.jpg
-- order-photos : privat, hanya pelanggan & mitra order itu   → {order_id}/issue-*.jpg, proof-*.jpg, chat-*.jpg
-- (Bucket partner-docs ada di bagian 14 bersama pendaftaran mitra.)

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true),
       ('order-photos', 'order-photos', false)
on conflict (id) do nothing;

create policy "avatar: semua boleh lihat"
  on storage.objects for select
  using (bucket_id = 'avatars');

create policy "avatar: unggah ke folder sendiri"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "avatar: ganti di folder sendiri"
  on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "avatar: hapus di folder sendiri"
  on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "foto order: pihak terkait atau admin boleh lihat"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'order-photos'
    and (public.is_admin() or exists (
      select 1 from public.orders o
      where o.id::text = (storage.foldername(name))[1]
        and auth.uid() in (o.customer_id, o.partner_id)))
  );

create policy "foto order: pihak terkait boleh unggah"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'order-photos'
    and exists (
      select 1 from public.orders o
      where o.id::text = (storage.foldername(name))[1]
        and auth.uid() in (o.customer_id, o.partner_id))
  );

-- Untuk Hapus Akun (bagian 19): pengguna menghapus foto kendala dan foto chat
-- miliknya sendiri setelah ordernya berakhir. Foto bukti pekerjaan tetap ada.
create policy "foto order: hapus foto sendiri setelah order berakhir"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'order-photos'
    and exists (
      select 1 from public.orders o
      where o.id::text = (storage.foldername(name))[1]
        and o.status in ('completed', 'cancelled')
        and ((o.customer_id = auth.uid() and o.issue_photo_path = storage.objects.name)
             or exists (select 1 from public.messages m
                        where m.order_id = o.id and m.sender_id = auth.uid()
                          and m.photo_path = storage.objects.name)))
  );


-- -----------------------------------------------------------------------------
-- 14. Pendaftaran mitra dan verifikasi admin (M6)
-- -----------------------------------------------------------------------------
-- Alur: Dokumen → Bukti Keahlian → Kuis → submit_application → admin
-- memutuskan lewat review_application. Status verifikasi tetap hanya ada di
-- profiles. Aplikasi tidak menulis langsung ke tabel di bawah: semua lewat
-- RPC, jadi skor kuis, status, dan catatan admin tidak bisa dipalsukan.

-- 14.1 Tabel --------------------------------------------------------------------

-- Satu pengajuan per mitra. NIK utuh TIDAK disimpan, hanya 4 digit terakhir.
create table public.partner_applications (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null unique references public.profiles (id) on delete cascade,
  nik_last4         text check (nik_last4 ~ '^[0-9]{4}$'),
  consent_version   text,                          -- persetujuan UU PDP
  consent_at        timestamptz,

  specialization    public.vehicle_type[] not null default '{}',
  experience_years  integer check (experience_years between 0 and 60),
  photo_code        text not null default          -- ditulis di kertas pada foto hasil kerja
    'MG-' || upper(substr(translate(gen_random_uuid()::text, '-01', ''), 1, 4)),
  tools             text[] not null default '{}',  -- montir: daftar alat yang dimiliki
  reference_name    text,                          -- montir: bengkel sebelumnya (opsional)
  reference_phone   text,
  business_name     text,                          -- bengkel
  business_address  text,
  business_lat      double precision,
  business_lng      double precision,
  mechanic_name     text,
  tow_type          text check (tow_type in ('flatbed', 'wheel_lift')),   -- derek
  tow_capacity_kg   integer check (tow_capacity_kg between 100 and 50000),

  quiz_passed       boolean not null default false,
  submitted_at      timestamptz,
  reviewer_id       uuid references public.profiles (id),
  review_note       text,
  reviewed_at       timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint partner_applications_isi_wajar
    check (char_length(consent_version) <= 20 and cardinality(tools) <= 50
           and char_length(reference_name) <= 100 and char_length(reference_phone) <= 20
           and char_length(business_name) <= 100 and char_length(business_address) <= 300
           and char_length(mechanic_name) <= 100)
);

-- Foto dokumen dan bukti keahlian. slot = urutan foto (foto hasil kerja 1–3).
create table public.partner_documents (
  id             uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.partner_applications (id) on delete cascade,
  doc_type       text not null,
  slot           integer not null default 1,
  storage_path   text not null unique,             -- bucket partner-docs
  is_verified    boolean,                          -- null = belum diperiksa, false = perlu diunggah ulang
  created_at     timestamptz not null default now(),
  unique (application_id, doc_type, slot),
  constraint partner_documents_jenis check (
    (doc_type in ('ktp', 'selfie_ktp', 'sim', 'stnk', 'kir', 'nib', 'certificate',
                  'toolkit', 'tow_truck_photo') and slot = 1)
    or (doc_type = 'work_photo' and slot between 1 and 3)
    or (doc_type = 'workshop_photo' and slot between 1 and 2))
);

-- Bank soal. Kunci jawaban (correct_index) tidak pernah dikirim ke aplikasi.
create table public.quiz_questions (
  id            serial primary key,
  scope         text not null check (scope in ('umum', 'motor', 'mobil', 'derek')),
  category      text not null check (category in ('mesin', 'kelistrikan', 'keselamatan')),
  question      text not null unique,
  options       jsonb not null check (jsonb_array_length(options) = 4),
  correct_index integer not null check (correct_index between 0 and 3),
  active        boolean not null default true
);

create table public.quiz_attempts (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references public.profiles (id) on delete cascade,
  question_ids    integer[] not null,
  option_order    integer[] not null,              -- urutan pilihan yang ditampilkan, 4 angka per soal
  answers         integer[],                       -- pilihan yang diketuk (0–3), null = kosong
  score           integer,
  total           integer not null default 15,
  category_scores jsonb,                           -- mis. {"mesin": 5, "kelistrikan": 4, "keselamatan": 3}
  passed          boolean,
  started_at      timestamptz not null default now(),
  finished_at     timestamptz
);

create index quiz_attempts_user_idx on public.quiz_attempts (user_id, started_at desc);

create trigger partner_applications_set_updated_at before update on public.partner_applications
  for each row execute function public.set_updated_at();

-- 14.2 Fungsi bantu ---------------------------------------------------------------

-- Pendaftaran hanya bisa diisi sebelum dikirim atau saat diminta revisi.
create function public.can_edit_application()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'partner'
      and verification_status in ('draft', 'needs_revision')
  );
$$;

-- Pengajuan milik pengguna yang login (dibuat bila belum ada). Baris profil
-- dikunci supaya pengajuan tidak berubah saat sedang dikirim.
create function public.editable_application()
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v_pengajuan public.partner_applications%rowtype;
begin
  perform 1 from public.profiles where id = auth.uid() for update;
  if not public.can_edit_application() then
    raise exception 'Pendaftaran tidak bisa diubah saat ini.' using errcode = '42501';
  end if;
  insert into public.partner_applications (user_id) values (auth.uid())
  on conflict (user_id) do nothing;
  select * into v_pengajuan from public.partner_applications where user_id = auth.uid();
  return v_pengajuan;
end;
$$;

-- Foto wajib per tipe mitra. Sama dengan DokumenMitra.wajib di aplikasi.
create function public.required_documents(p_type public.partner_type)
returns table (doc_type text, slot integer)
language sql immutable set search_path = ''
as $$
  select d.doc_type, d.slot
  from (values
    ('montir',  'ktp', 1), ('montir',  'selfie_ktp', 1), ('montir', 'sim', 1), ('montir', 'stnk', 1),
    ('montir',  'work_photo', 1), ('montir', 'work_photo', 2), ('montir', 'work_photo', 3),
    ('montir',  'toolkit', 1),
    ('bengkel', 'ktp', 1), ('bengkel', 'selfie_ktp', 1),
    ('bengkel', 'workshop_photo', 1), ('bengkel', 'workshop_photo', 2),
    ('towing',  'ktp', 1), ('towing',  'selfie_ktp', 1), ('towing', 'sim', 1), ('towing', 'stnk', 1),
    ('towing',  'kir', 1), ('towing', 'tow_truck_photo', 1), ('towing', 'toolkit', 1)
  ) as d (tipe, doc_type, slot)
  where d.tipe = p_type::text;
$$;

-- Soal untuk aplikasi: tanpa kunci jawaban, pilihan sesuai urutan acak.
create function public.quiz_payload(p_attempt public.quiz_attempts)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'attempt_id', p_attempt.id,
    'seconds_left', greatest(0, extract(epoch from
        p_attempt.started_at + interval '20 minutes' - now()))::integer,
    'questions', (
      select jsonb_agg(jsonb_build_object(
               'question', q.question,
               'options', (select jsonb_agg(q.options -> o.asli order by o.ke)
                           from unnest(p_attempt.option_order[(u.n - 1) * 4 + 1 : u.n * 4])
                                with ordinality as o (asli, ke))
             ) order by u.n)
      from unnest(p_attempt.question_ids) with ordinality as u (id, n)
      join public.quiz_questions q on q.id = u.id));
$$;

-- 14.3 RPC mitra ------------------------------------------------------------------

-- Menyimpan isian. Parameter null = tidak diubah, teks kosong = dikosongkan.
-- Tanpa parameter: hanya membuka (membuat) pengajuan.
create function public.save_application(
  p_nik_last4        text default null,
  p_consent_version  text default null,
  p_specialization   public.vehicle_type[] default null,
  p_experience_years integer default null,
  p_tools            text[] default null,
  p_reference_name   text default null,
  p_reference_phone  text default null,
  p_business_name    text default null,
  p_business_address text default null,
  p_business_lat     double precision default null,
  p_business_lng     double precision default null,
  p_mechanic_name    text default null,
  p_tow_type         text default null,
  p_tow_capacity_kg  integer default null
)
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v public.partner_applications%rowtype;
begin
  v := public.editable_application();
  if p_nik_last4 is not null and p_nik_last4 !~ '^[0-9]{4}$' then
    raise exception 'Isi 4 digit terakhir NIK.' using errcode = '22023';
  end if;
  update public.partner_applications a
  set nik_last4        = coalesce(p_nik_last4, a.nik_last4),
      consent_version  = coalesce(p_consent_version, a.consent_version),
      consent_at       = case when p_consent_version is not null
                                and p_consent_version is distinct from a.consent_version
                              then now() else a.consent_at end,
      specialization   = coalesce(p_specialization, a.specialization),
      experience_years = coalesce(p_experience_years, a.experience_years),
      tools            = coalesce(p_tools, a.tools),
      reference_name   = nullif(trim(coalesce(p_reference_name, a.reference_name)), ''),
      reference_phone  = nullif(trim(coalesce(p_reference_phone, a.reference_phone)), ''),
      business_name    = nullif(trim(coalesce(p_business_name, a.business_name)), ''),
      business_address = nullif(trim(coalesce(p_business_address, a.business_address)), ''),
      business_lat     = coalesce(p_business_lat, a.business_lat),
      business_lng     = coalesce(p_business_lng, a.business_lng),
      mechanic_name    = nullif(trim(coalesce(p_mechanic_name, a.mechanic_name)), ''),
      tow_type         = coalesce(p_tow_type, a.tow_type),
      tow_capacity_kg  = coalesce(p_tow_capacity_kg, a.tow_capacity_kg)
  where a.id = v.id
  returning * into v;
  return v;
end;
$$;

-- Mencatat foto yang sudah diunggah ke folder sendiri. Mengembalikan path foto
-- lama yang digantikan (null bila tidak ada) supaya aplikasi menghapusnya.
create function public.save_document(p_doc_type text, p_slot integer, p_path text)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_pengajuan public.partner_applications%rowtype;
  v_lama      text;
begin
  v_pengajuan := public.editable_application();
  if p_path is null
     or p_path not like auth.uid()::text || '/' || replace(p_doc_type, '_', '\_') || '-%'
     or not exists (select 1 from storage.objects
                    where bucket_id = 'partner-docs' and name = p_path) then
    raise exception 'Foto belum terunggah. Coba unggah ulang.' using errcode = '22023';
  end if;

  select storage_path into v_lama from public.partner_documents
  where application_id = v_pengajuan.id and doc_type = p_doc_type and slot = p_slot;

  insert into public.partner_documents (application_id, doc_type, slot, storage_path)
  values (v_pengajuan.id, p_doc_type, p_slot, p_path)
  on conflict (application_id, doc_type, slot) do update
    set storage_path = excluded.storage_path, is_verified = null, created_at = now();
  return nullif(v_lama, p_path);
end;
$$;

-- Memulai kuis: 15 soal acak (5 per kategori) sesuai spesialisasi. Kuis yang
-- masih berjalan dilanjutkan, bukan diulang. Batas 20 menit, maksimal 3
-- percobaan, jeda 24 jam.
create function public.start_quiz()
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_pengajuan public.partner_applications%rowtype;
  v_percobaan public.quiz_attempts%rowtype;
  v_lingkup   text[];
  v_soal      integer[];
  v_urutan    integer[];
  v_jumlah    integer;
begin
  v_pengajuan := public.editable_application();
  if v_pengajuan.quiz_passed then
    raise exception 'Kamu sudah lulus kuis.' using errcode = '22023';
  end if;

  select * into v_percobaan from public.quiz_attempts
  where user_id = auth.uid() order by started_at desc limit 1;
  if found then
    if v_percobaan.finished_at is null
       and v_percobaan.started_at > now() - interval '20 minutes' then
      return public.quiz_payload(v_percobaan);
    end if;
    select count(*) into v_jumlah from public.quiz_attempts where user_id = auth.uid();
    if v_jumlah >= 3 then
      raise exception 'Kesempatan kuis sudah habis (3 percobaan).' using errcode = '22023';
    end if;
    if coalesce(v_percobaan.finished_at, v_percobaan.started_at) > now() - interval '24 hours' then
      raise exception 'Kuis bisa diulang 24 jam setelah percobaan terakhir.' using errcode = '22023';
    end if;
  end if;

  select array['umum', 'derek'] into v_lingkup
  from public.profiles where id = auth.uid() and partner_type = 'towing';
  if v_lingkup is null then
    if cardinality(v_pengajuan.specialization) = 0 then
      raise exception 'Lengkapi bukti keahlian dulu.' using errcode = '22023';
    end if;
    v_lingkup := array['umum'] || v_pengajuan.specialization::text[];
  end if;

  select array_agg(id order by random()) into v_soal
  from (select id, row_number() over (partition by category order by random()) as ke
        from public.quiz_questions where active and scope = any (v_lingkup)) s
  where ke <= 5;
  if coalesce(cardinality(v_soal), 0) <> 15 then
    raise exception 'Bank soal belum siap. Coba lagi nanti.' using errcode = '22023';
  end if;
  select array_agg(pilihan order by n, acak) into v_urutan
  from (select n, pilihan, random() as acak
        from generate_series(1, 15) n, generate_series(0, 3) pilihan) p;

  insert into public.quiz_attempts (user_id, question_ids, option_order)
  values (auth.uid(), v_soal, v_urutan)
  returning * into v_percobaan;
  return public.quiz_payload(v_percobaan);
end;
$$;

-- Menilai kuis di server. Lulus bila minimal 11 dari 15 benar. Toleransi 1
-- menit untuk koneksi lambat; lebih dari itu semua jawaban dianggap kosong.
-- Mengirim ulang (koneksi putus) mengembalikan hasil yang sama.
create function public.submit_quiz(p_attempt_id uuid, p_answers integer[])
returns public.quiz_attempts
language plpgsql security definer set search_path = ''
as $$
declare
  v           public.quiz_attempts%rowtype;
  v_skor      integer;
  v_kategori  jsonb;
begin
  select * into v from public.quiz_attempts
  where id = p_attempt_id and user_id = auth.uid() for update;
  if not found then
    raise exception 'Kuis tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v.finished_at is not null then
    return v;
  end if;
  if v.started_at < now() - interval '21 minutes' then
    p_answers := null;
  end if;

  with nilai as (
    select q.category,
           coalesce(p_answers[u.n] between 0 and 3
                    and v.option_order[(u.n - 1) * 4 + p_answers[u.n] + 1] = q.correct_index,
                    false) as benar
    from unnest(v.question_ids) with ordinality as u (id, n)
    join public.quiz_questions q on q.id = u.id
  ), per_kategori as (
    select category, count(*) filter (where benar)::integer as benar from nilai group by category
  )
  select sum(benar), jsonb_object_agg(category, benar) into v_skor, v_kategori from per_kategori;

  update public.quiz_attempts
  set answers = p_answers, score = v_skor, category_scores = v_kategori,
      passed = v_skor >= 11, finished_at = now()
  where id = v.id
  returning * into v;

  if v.passed then
    update public.partner_applications set quiz_passed = true where user_id = auth.uid();
  end if;
  return v;
end;
$$;

-- Mengirim pengajuan ke admin setelah semua langkah lengkap.
create function public.submit_application()
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v         public.partner_applications%rowtype;
  v_tipe    public.partner_type;
  v_lengkap boolean;
begin
  v := public.editable_application();
  select partner_type into v_tipe from public.profiles where id = auth.uid();

  if v.nik_last4 is null or v.consent_at is null then
    raise exception 'Lengkapi dokumen identitas dan persetujuan dulu.' using errcode = '22023';
  end if;
  if exists (
    select 1 from public.required_documents(v_tipe) w
    where not exists (select 1 from public.partner_documents d
                      where d.application_id = v.id and d.doc_type = w.doc_type and d.slot = w.slot)
  ) then
    raise exception 'Masih ada foto wajib yang belum diunggah.' using errcode = '22023';
  end if;
  if exists (select 1 from public.partner_documents
             where application_id = v.id and is_verified = false) then
    raise exception 'Unggah ulang foto yang diminta admin dulu.' using errcode = '22023';
  end if;
  v_lengkap := v.experience_years is not null and case v_tipe
    when 'montir'  then cardinality(v.specialization) > 0
    when 'bengkel' then cardinality(v.specialization) > 0 and v.business_name is not null
                        and v.business_address is not null and v.business_lat is not null
                        and v.business_lng is not null and v.mechanic_name is not null
    else v.tow_type is not null and v.tow_capacity_kg is not null
  end;
  if not v_lengkap then
    raise exception 'Lengkapi data bukti keahlian dulu.' using errcode = '22023';
  end if;
  if not v.quiz_passed then
    raise exception 'Selesaikan kuis dulu (minimal 11 dari 15 benar).' using errcode = '22023';
  end if;

  update public.partner_applications set submitted_at = now()
  where id = v.id returning * into v;
  update public.profiles set verification_status = 'pending_verification' where id = auth.uid();
  return v;
end;
$$;

-- Pengajuan yang ditolak boleh diulang setelah 7 hari. Hasil kuis tetap berlaku.
create function public.restart_application()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.profiles p
    join public.partner_applications a on a.user_id = p.id
    where p.id = auth.uid() and p.verification_status = 'rejected'
      and a.reviewed_at <= now() - interval '7 days'
  ) then
    raise exception 'Pendaftaran bisa diulang 7 hari setelah ditolak.' using errcode = '22023';
  end if;
  update public.profiles set verification_status = 'draft' where id = auth.uid();
  update public.partner_applications
  set review_note = null, reviewed_at = null, reviewer_id = null, submitted_at = null
  where user_id = auth.uid();
end;
$$;

-- 14.4 RPC admin ------------------------------------------------------------------

-- Keputusan admin: verified (masa percobaan), needs_revision (foto yang
-- ditandai harus diunggah ulang), atau rejected. File foto dihapus aplikasi
-- lewat Storage API setelah keputusan (SQL tidak bisa menghapus file).
create function public.review_application(
  p_user_id        uuid,
  p_decision       public.verification_status,
  p_note           text default null,
  p_revise_doc_ids uuid[] default '{}'
)
returns public.partner_applications
language plpgsql security definer set search_path = ''
as $$
declare
  v         public.partner_applications%rowtype;
  v_mitra   public.profiles%rowtype;
  v_catatan text := nullif(trim(coalesce(p_note, '')), '');
begin
  if not public.is_admin() then
    raise exception 'Hanya admin yang bisa memeriksa pengajuan.' using errcode = '42501';
  end if;
  select * into v_mitra from public.profiles where id = p_user_id for update;
  select * into v from public.partner_applications where user_id = p_user_id;
  if v.id is null or v_mitra.verification_status is distinct from 'pending_verification' then
    raise exception 'Pengajuan ini sudah tidak menunggu verifikasi.' using errcode = '22023';
  end if;
  if p_decision is null or p_decision not in ('verified', 'needs_revision', 'rejected') then
    raise exception 'Keputusan tidak dikenal.' using errcode = '22023';
  end if;
  if p_decision <> 'verified' and v_catatan is null then
    raise exception 'Tulis catatan untuk mitra dulu.' using errcode = '22023';
  end if;

  update public.partner_documents
  set is_verified = case
        when p_decision = 'verified' then true
        when p_decision = 'needs_revision' then not (id = any (coalesce(p_revise_doc_ids, '{}')))
        else is_verified end
  where application_id = v.id;

  update public.partner_applications
  set reviewer_id = auth.uid(), review_note = v_catatan, reviewed_at = now()
  where id = v.id returning * into v;

  if p_decision = 'verified' then
    -- Belum memilih layanan (layar 41): isi layanan yang sesuai keahliannya,
    -- supaya mitra baru langsung bisa menerima order.
    if not exists (select 1 from public.partner_services where partner_id = p_user_id) then
      insert into public.partner_services (partner_id, catalog_id)
      select p_user_id, c.id from public.service_catalog c
      where c.is_active and case when v_mitra.partner_type = 'towing'
        then c.service_type = 'towing'
        else c.service_type <> 'towing' and c.is_light and c.vehicle_type = any (v.specialization) end;
      if v_mitra.partner_type <> 'towing' then
        update public.profiles set vehicle_types = v.specialization where id = p_user_id;
      end if;
    end if;
    update public.profiles
    set verification_status = 'verified', verified_at = now(), is_probation = true,
        -- Pelanggan mengenal bengkel dari nama bengkelnya, bukan nama pemilik.
        full_name = case when partner_type = 'bengkel' then v.business_name else full_name end
    where id = p_user_id;
  else
    update public.profiles set verification_status = p_decision where id = p_user_id;
  end if;
  return v;
end;
$$;

-- 14.5 Alat demo: mengulang pendaftaran akun contoh ---------------------------------
create function public.demo_reset_application()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.profiles p
    join public.partner_applications a on a.user_id = p.id
    where p.id = auth.uid() and p.is_demo and p.role = 'partner'
  ) then
    raise exception 'Hanya untuk akun demo pendaftaran mitra.' using errcode = '42501';
  end if;
  delete from public.quiz_attempts where user_id = auth.uid();
  delete from public.partner_applications where user_id = auth.uid();
  delete from public.partner_services where partner_id = auth.uid();
  update public.profiles
  set verification_status = 'draft', verified_at = null, is_probation = false, is_online = false
  where id = auth.uid();
end;
$$;

-- 14.6 RLS dan hak akses ------------------------------------------------------------

alter table public.partner_applications enable row level security;
alter table public.partner_documents    enable row level security;
alter table public.quiz_questions       enable row level security;
alter table public.quiz_attempts        enable row level security;

create policy "pengajuan: pemilik atau admin boleh baca"
  on public.partner_applications for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

create policy "dokumen mitra: pemilik atau admin boleh baca"
  on public.partner_documents for select to authenticated
  using (public.is_admin() or exists (
    select 1 from public.partner_applications a
    where a.id = application_id and a.user_id = auth.uid()));

create policy "dokumen mitra: admin menghapus setelah keputusan"
  on public.partner_documents for delete to authenticated
  using (public.is_admin());

create policy "soal kuis: hanya admin"
  on public.quiz_questions for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "hasil kuis: pemilik atau admin boleh baca"
  on public.quiz_attempts for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

revoke all on public.partner_applications, public.partner_documents,
              public.quiz_questions, public.quiz_attempts from anon, authenticated;
grant select on public.partner_applications, public.quiz_attempts to authenticated;
grant select, delete on public.partner_documents to authenticated;
grant select, insert, update, delete on public.quiz_questions to authenticated;
grant usage, select on sequence public.quiz_questions_id_seq to authenticated;
grant all on public.partner_applications, public.partner_documents,
             public.quiz_questions, public.quiz_attempts to service_role;
grant all on sequence public.quiz_questions_id_seq to service_role;

-- Fungsi bantu internal: hanya dipanggil fungsi server lain.
revoke execute on function
  public.editable_application(),
  public.required_documents(public.partner_type),
  public.quiz_payload(public.quiz_attempts)
from public, anon, authenticated;

revoke execute on function
  public.can_edit_application(),
  public.save_application(text, text, public.vehicle_type[], integer, text[], text, text, text, text,
                          double precision, double precision, text, text, integer),
  public.save_document(text, integer, text),
  public.start_quiz(),
  public.submit_quiz(uuid, integer[]),
  public.submit_application(),
  public.restart_application(),
  public.review_application(uuid, public.verification_status, text, uuid[]),
  public.demo_reset_application()
from public, anon;
grant execute on function
  public.can_edit_application(),
  public.save_application(text, text, public.vehicle_type[], integer, text[], text, text, text, text,
                          double precision, double precision, text, text, integer),
  public.save_document(text, integer, text),
  public.start_quiz(),
  public.submit_quiz(uuid, integer[]),
  public.submit_application(),
  public.restart_application(),
  public.review_application(uuid, public.verification_status, text, uuid[]),
  public.demo_reset_application()
to authenticated;

-- 14.7 Foto dokumen: bucket privat -------------------------------------------------
-- partner-docs → {user_id}/{doc_type}-{uuid}.jpg. Hanya pemilik dan admin yang
-- bisa membuka (signed URL 60 detik). Setelah dikirim, mitra tidak bisa lagi
-- menambah foto sampai admin memutuskan. Menghapus milik sendiri selalu boleh
-- (hak hapus data, UU PDP).
insert into storage.buckets (id, name, public)
values ('partner-docs', 'partner-docs', false)
on conflict (id) do nothing;

create policy "dokumen mitra: pemilik atau admin boleh lihat"
  on storage.objects for select to authenticated
  using (bucket_id = 'partner-docs'
         and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));

create policy "dokumen mitra: unggah ke folder sendiri"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'partner-docs'
              and (storage.foldername(name))[1] = auth.uid()::text
              and public.can_edit_application());

create policy "dokumen mitra: pemilik atau admin menghapus"
  on storage.objects for delete to authenticated
  using (bucket_id = 'partner-docs'
         and (public.is_admin() or (storage.foldername(name))[1] = auth.uid()::text));

-- 14.8 Realtime: keputusan admin langsung sampai ke HP mitra --------------------------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public'
                       and tablename = 'partner_applications') then
    alter publication supabase_realtime add table public.partner_applications;
  end if;
end;
$$;


-- -----------------------------------------------------------------------------
-- 15. Servis di Dealer Resmi (M7, simulasi)
-- -----------------------------------------------------------------------------
-- Tidak ada sambungan ke dealer sungguhan: nama dealer pelesetan, booking
-- langsung dikonfirmasi, dan status dimajukan lewat tombol simulasi. Jam buka
-- dealer selalu dihitung dalam WIB (Asia/Jakarta), apa pun zona waktu HP.

-- 15.1 Tabel --------------------------------------------------------------------

create table public.dealers (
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
create table public.dealer_bookings (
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

create index dealer_bookings_customer_idx
  on public.dealer_bookings (customer_id, created_at desc);
create index dealer_bookings_slot_idx
  on public.dealer_bookings (dealer_id, scheduled_at)
  where status in ('confirmed', 'vehicle_received', 'in_progress');
-- Satu kendaraan hanya punya satu booking berjalan (jatah gratis tidak terpakai dua kali).
create unique index dealer_bookings_satu_per_kendaraan
  on public.dealer_bookings (vehicle_id)
  where status in ('confirmed', 'vehicle_received', 'in_progress');

create trigger dealer_bookings_set_updated_at before update on public.dealer_bookings
  for each row execute function public.set_updated_at();

-- 15.2 Slot jam dan daftar dealer -------------------------------------------------

-- Jam yang masih bisa dipesan pada satu tanggal, minimal 1 jam dari sekarang.
-- is_full = booking berjalan di jam itu sudah mencapai kapasitas dealer.
create function public.dealer_slots(p_dealer_id uuid, p_date date)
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
create function public.nearby_dealers(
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
create function public.claim_dealer_slot(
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
create function public.own_dealer_booking(p_booking_id uuid)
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

-- Fungsi bantu internal: odometer servis terakhir (km), dari order dan booking
-- dealer selesai serta isian pelanggan. Null bila belum pernah dicatat.
create function public.last_odometer(p_vehicle_id uuid)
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

create function public.create_dealer_booking(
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

create function public.reschedule_dealer_booking(p_booking_id uuid, p_scheduled_at timestamptz)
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

create function public.cancel_dealer_booking(p_booking_id uuid, p_reason text)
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
create function public.advance_dealer_booking(p_booking_id uuid, p_odometer_km integer default null)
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

create policy "dealer: semua pengguna boleh baca"
  on public.dealers for select to authenticated
  using (true);

create policy "dealer: hanya admin mengubah"
  on public.dealers for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "booking dealer: pemilik atau admin boleh baca"
  on public.dealer_bookings for select to authenticated
  using (customer_id = auth.uid() or public.is_admin());

revoke all on public.dealers, public.dealer_bookings from anon, authenticated;
grant select, insert, update, delete on public.dealers to authenticated;
grant select on public.dealer_bookings to authenticated;
grant all on public.dealers, public.dealer_bookings to service_role;

revoke execute on function
  public.claim_dealer_slot(uuid, timestamptz, uuid),
  public.own_dealer_booking(uuid),
  public.last_odometer(uuid)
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


-- -----------------------------------------------------------------------------
-- 16. Pengingat servis
-- -----------------------------------------------------------------------------

-- 16.1 Pencatatan otomatis -------------------------------------------------------

-- Fungsi bantu internal: mencatat servis selesai. p_catalog_id null = semua
-- paket Servis Berkala untuk jenis kendaraan itu. Catatan yang lebih baru
-- tidak ditimpa.
create function public.record_service(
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
create function public.record_order_service()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.record_service(new.vehicle_id, new.package_id, new.odometer_km,
    (coalesce(new.completed_at, now()) at time zone 'Asia/Jakarta')::date);
  return null;
end;
$$;

create trigger orders_catat_servis
  after insert or update of status on public.orders
  for each row
  when (new.status = 'completed' and new.service_type = 'routine'
        and not new.needs_towing and new.odometer_km is not null)
  execute function public.record_order_service();

-- Servis di dealer sudah termasuk oli & filter, jadi semua paket ikut tercatat.
create function public.record_dealer_service()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.record_service(new.vehicle_id, null, new.odometer_km,
    (now() at time zone 'Asia/Jakarta')::date);
  return null;
end;
$$;

create trigger dealer_bookings_catat_servis
  after update of status on public.dealer_bookings
  for each row
  when (new.status = 'completed' and old.status <> 'completed')
  execute function public.record_dealer_service();

-- 16.2 Isian pelanggan ------------------------------------------------------------

-- Pelanggan mengisi km servis terakhir di luar MontirGo. p_catalog_id null =
-- semua paket; p_km null = isian dihapus. Paket yang sudah tercatat dari servis
-- selesai tidak ditimpa.
create function public.set_last_service(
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


-- -----------------------------------------------------------------------------
-- 17. Mitra favorit
-- -----------------------------------------------------------------------------
-- Pelanggan menandai mitra langganannya dengan ikon hati (layar 14 dan 16).
-- Favorit tidak mengubah pencarian: Darurat dan Derek tetap dikirim ke mitra
-- terdekat; di Servis Berkala pelanggan sendiri yang memilih mitranya.

create table public.favorites (
  customer_id uuid not null references public.profiles (id) on delete cascade,
  partner_id  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (customer_id, partner_id)
);

create index favorites_partner_idx on public.favorites (partner_id);

-- Menandai (true) atau melepas (false). Aman dipanggil berulang.
create function public.set_favorite(p_partner_id uuid, p_favorite boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not p_favorite then
    delete from public.favorites
    where customer_id = auth.uid() and partner_id = p_partner_id;
    return;
  end if;

  if not exists (select 1 from public.profiles where id = auth.uid() and role = 'customer') then
    raise exception 'Hanya pelanggan yang bisa menyimpan mitra favorit.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles
                 where id = p_partner_id and role = 'partner' and verification_status = 'verified') then
    raise exception 'Mitra ini tidak bisa disimpan sebagai favorit.' using errcode = 'P0002';
  end if;

  insert into public.favorites (customer_id, partner_id)
  values (auth.uid(), p_partner_id)
  on conflict do nothing;
end;
$$;

-- Daftar favorit pengguna yang login. Lewat RPC karena RLS profil hanya membuka
-- mitra yang pernah berbagi order; di sini pun tanpa nomor HP dan lokasi.
create function public.my_favorites()
returns table (
  id           uuid,
  full_name    text,
  partner_type public.partner_type,
  rating_avg   numeric,
  rating_count integer,
  is_available boolean
)
language sql stable security definer set search_path = ''
as $$
  select p.id, p.full_name, p.partner_type, p.rating_avg, p.rating_count,
         p.is_online and p.verification_status = 'verified'
           -- sama dengan nearby_partners: aplikasinya masih terbuka
           and (p.is_demo or coalesce(pp.updated_at > now() - interval '15 minutes', false))
  from public.favorites f
  join public.profiles p on p.id = f.partner_id
  left join public.partner_presence pp on pp.partner_id = p.id
  where f.customer_id = auth.uid()
  order by f.created_at desc, p.full_name;
$$;

alter table public.favorites enable row level security;

create policy "favorit: pemilik atau admin boleh baca"
  on public.favorites for select to authenticated
  using (customer_id = auth.uid() or public.is_admin());

revoke all on public.favorites from anon, authenticated;
grant select on public.favorites to authenticated;
grant all on public.favorites to service_role;

revoke execute on function public.set_favorite(uuid, boolean), public.my_favorites() from public, anon;
grant execute on function public.set_favorite(uuid, boolean), public.my_favorites() to authenticated;

-- -----------------------------------------------------------------------------
-- 18. Alamat tersimpan dan kontak darurat
-- -----------------------------------------------------------------------------
-- Alamat dipakai sebagai pilihan cepat di layar Pilih Lokasi; kontak darurat
-- tampil di tombol SOS (layar 15). Isinya pribadi: hanya pemilik yang bisa
-- membaca dan mengubah, admin pun tidak.

create table public.saved_addresses (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  label      text not null check (char_length(trim(label)) between 1 and 30),
  address    text check (char_length(address) <= 200),
  lat        double precision not null check (lat between -90 and 90),
  lng        double precision not null check (lng between -180 and 180),
  created_at timestamptz not null default now()
);

create index saved_addresses_user_idx on public.saved_addresses (user_id);

create table public.emergency_contacts (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  name       text not null check (char_length(trim(name)) between 1 and 40),
  phone      text not null check (phone ~ '^(08|\+628)[0-9]{8,12}$'),
  created_at timestamptz not null default now()
);

create index emergency_contacts_user_idx on public.emergency_contacts (user_id);

-- Batas jumlah per pengguna: 10 alamat, 3 kontak darurat.
create function public.batasi_data_pribadi()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_jumlah integer;
begin
  if tg_table_name = 'saved_addresses' then
    select count(*) into v_jumlah from public.saved_addresses where user_id = new.user_id;
    if v_jumlah >= 10 then
      raise exception 'Maksimal 10 alamat tersimpan. Hapus salah satu dulu.' using errcode = 'P0001';
    end if;
  else
    select count(*) into v_jumlah from public.emergency_contacts where user_id = new.user_id;
    if v_jumlah >= 3 then
      raise exception 'Maksimal 3 kontak darurat. Hapus salah satu dulu.' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;

create trigger saved_addresses_batas
  before insert on public.saved_addresses
  for each row execute function public.batasi_data_pribadi();

create trigger emergency_contacts_batas
  before insert on public.emergency_contacts
  for each row execute function public.batasi_data_pribadi();

alter table public.saved_addresses    enable row level security;
alter table public.emergency_contacts enable row level security;

create policy "alamat tersimpan: hanya pemilik"
  on public.saved_addresses for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "kontak darurat: hanya pemilik"
  on public.emergency_contacts for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

revoke all on public.saved_addresses, public.emergency_contacts from anon, authenticated;
grant select, insert, update, delete on public.saved_addresses, public.emergency_contacts to authenticated;
grant all on public.saved_addresses, public.emergency_contacts to service_role;

revoke execute on function public.batasi_data_pribadi() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 19. Hapus akun
-- -----------------------------------------------------------------------------
-- Data pribadi dihapus. Catatan transaksi (harga, tanggal, layanan) tetap ada
-- tanpa identitas karena juga milik pihak lain di order itu; pelanggan, mitra,
-- dan pembukuan masih membutuhkannya. Karena itu profiles tidak lagi ikut
-- terhapus otomatis bersama auth.users: trigger di bawah yang mengurusnya, baik
-- akun dihapus dari aplikasi maupun dari dashboard Supabase.

create function public.anonymize_user(p_user_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_samar constant text := 'Akun dihapus';
begin
  -- Data yang hanya milik pengguna ini.
  delete from public.vehicles             where user_id = p_user_id;
  delete from public.saved_addresses      where user_id = p_user_id;
  delete from public.emergency_contacts   where user_id = p_user_id;
  delete from public.favorites            where p_user_id in (customer_id, partner_id);
  delete from public.partner_presence     where partner_id = p_user_id;
  delete from public.partner_locations    where partner_id = p_user_id;
  delete from public.partner_services     where partner_id = p_user_id;
  delete from public.partner_applications where user_id = p_user_id;
  delete from public.quiz_attempts        where user_id = p_user_id;

  -- Order sebagai pelanggan: lokasi dibulatkan ke ±1 km, teks bebas dihapus.
  update public.orders
  set customer_name     = case when customer_name is not null then v_samar end,
      pickup_lat        = round(pickup_lat::numeric, 2),
      pickup_lng        = round(pickup_lng::numeric, 2),
      pickup_address    = null,
      dropoff_lat       = round(dropoff_lat::numeric, 2),
      dropoff_lng       = round(dropoff_lng::numeric, 2),
      dropoff_address   = null,
      towing_lat        = round(towing_lat::numeric, 2),
      towing_lng        = round(towing_lng::numeric, 2),
      towing_address    = null,
      issue_description = null,
      issue_photo_path  = null
  where customer_id = p_user_id;
  update public.orders set partner_name = v_samar where partner_id = p_user_id;
  update public.orders set cancel_note = null where cancelled_by = p_user_id;

  update public.dealer_bookings
  set notes         = null,
      visit_address = null,
      visit_lat     = round(visit_lat::numeric, 2),
      visit_lng     = round(visit_lng::numeric, 2)
  where customer_id = p_user_id;
  update public.messages set body = '(pesan dihapus)', photo_path = null where sender_id = p_user_id;
  update public.reviews  set comment = null where customer_id = p_user_id;

  -- Tanpa catatan transaksi, profilnya dihapus sekalian. Selain itu disamarkan.
  begin
    delete from public.profiles where id = p_user_id;
  exception when foreign_key_violation then
    update public.profiles
    set full_name = v_samar, phone = null, avatar_url = null, is_online = false,
        verification_status = case when role = 'partner'
                                   then 'suspended'::public.verification_status end,
        deleted_at = now()
    where id = p_user_id;
  end;
end;
$$;

create function public.on_auth_user_deleted()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.anonymize_user(old.id);
  return old;
end;
$$;

create trigger on_auth_user_deleted
  after delete on auth.users
  for each row execute function public.on_auth_user_deleted();

-- Alasan akun belum boleh dihapus, atau null bila boleh. Aplikasi memeriksanya
-- sebelum menghapus foto, supaya tidak ada yang terhapus setengah jalan.
create function public.delete_account_blocker()
returns text
language sql stable security definer set search_path = ''
as $$
  select case
    when p.id is null or p.deleted_at is not null then 'Akun tidak ditemukan.'
    when p.is_demo then 'Akun contoh untuk demo tidak bisa dihapus.'
    when p.role = 'admin' then 'Akun admin tidak bisa dihapus dari aplikasi.'
    when exists (
      select 1 from public.orders o
      where auth.uid() in (o.customer_id, o.partner_id)
        and (o.status in ('accepted', 'on_the_way', 'in_progress')
             or (o.status = 'searching' and o.search_expires_at > now()))
    ) then 'Masih ada pesanan yang berjalan. Selesaikan atau batalkan dulu.'
    when exists (
      select 1 from public.orders o
      where o.customer_id = auth.uid() and o.status = 'completed'
        and o.payment_status in ('unpaid', 'held')
    ) then 'Masih ada pesanan yang belum lunas. Lunasi dulu.'
    when exists (
      select 1 from public.dealer_bookings b
      where b.customer_id = auth.uid() and b.status not in ('completed', 'cancelled')
    ) then 'Masih ada booking dealer yang berjalan. Selesaikan atau batalkan dulu.'
  end
  from (select auth.uid() as id) saya
  left join public.profiles p on p.id = saya.id;
$$;

create function public.delete_my_account()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_halangan text;
begin
  -- Order baru untuk akun ini menunggu sampai penghapusan selesai.
  perform 1 from public.profiles where id = auth.uid() for update;
  v_halangan := public.delete_account_blocker();
  if v_halangan is not null then
    raise exception '%', v_halangan using errcode = '22023';
  end if;

  -- Pencarian yang sudah habis waktunya tetapi belum ditutup.
  update public.orders
  set status = 'cancelled', cancel_reason = 'no_partner',
      payment_status = case when payment_status = 'held' then 'refunded' else payment_status end
  where auth.uid() in (customer_id, partner_id) and status = 'searching';

  delete from auth.users where id = auth.uid();
end;
$$;

revoke execute on function public.anonymize_user(uuid), public.on_auth_user_deleted()
from public, anon, authenticated;
revoke execute on function public.delete_account_blocker(), public.delete_my_account()
from public, anon;
grant execute on function public.delete_account_blocker(), public.delete_my_account()
to authenticated;
