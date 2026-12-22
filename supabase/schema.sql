-- =============================================================================
-- MontirGo — skema database Lapis 1 (M1)
-- =============================================================================
-- Jalankan sekali di proyek Supabase BARU: Dashboard → SQL Editor → tempel isi
-- file ini → Run. Setelah itu jalankan seed.sql (lihat supabase/README.md).
--
-- Rujukan: docs/2026-12-17-desain-teknis.md bagian 3 (skema), 4 (tarif).
-- Tabel Lapis 2–3 (chat, pendaftaran mitra, kuis, dealer, dst.) ditambahkan di
-- M6/M7 sebagai file terpisah supaya file ini tetap mudah dibaca.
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
  id                  uuid primary key references auth.users (id) on delete cascade,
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
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),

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

  accepted_at             timestamptz,
  completed_at            timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),

  constraint orders_derek_wajib_tujuan
    check (service_type <> 'towing' or (dropoff_lat is not null and dropoff_lng is not null)),
  constraint orders_harga_wajar
    check (coalesce(estimated_price, 0) >= 0 and coalesce(final_price, 0) >= 0),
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
  comment     text,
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
-- pelanggan bisa melihat nama mitranya dan sebaliknya.
create function public.shares_order_with(p_profile_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.orders
    where (customer_id = auth.uid() and partner_id = p_profile_id)
       or (partner_id = auth.uid() and customer_id = p_profile_id)
  );
$$;

-- Apakah mitra yang login boleh melihat order 'searching' tanpa mitra dengan
-- jenis layanan ini? Syarat: verified, sedang online, dan tipenya cocok
-- (derek hanya untuk mitra towing; darurat untuk montir & bengkel).
create function public.can_see_open_order(p_service_type public.service_type)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid()
      and role = 'partner'
      and verification_status = 'verified'
      and is_online
      and case p_service_type
            when 'towing'    then partner_type = 'towing'
            when 'emergency' then partner_type in ('montir', 'bengkel')
            else false   -- servis berkala selalu ditujukan ke mitra tertentu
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

  insert into public.profiles (id, full_name, phone, role, partner_type, verification_status)
  values (
    new.id,
    coalesce(meta ->> 'full_name', ''),
    meta ->> 'phone',
    v_role,
    v_tipe,
    case when v_role = 'partner' then 'draft'::public.verification_status end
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
create function public.prepare_new_order()
returns trigger
language plpgsql set search_path = ''
as $$
declare
  v_paket public.service_catalog%rowtype;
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
  else
    new.partner_id := null;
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
    if coalesce(new.estimated_price, 0) <= 0 then
      raise exception 'Estimasi biaya belum ada, pembayaran digital belum bisa dipakai.'
        using errcode = '22023';
    end if;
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
  new.accepted_at       := null;
  new.completed_at      := null;
  return new;
end;
$$;

create trigger orders_prepare_insert before insert on public.orders
  for each row execute function public.prepare_new_order();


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
  select * into v_mitra from public.profiles where id = auth.uid();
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

  -- Masa percobaan: hanya layanan ringan, maksimal 3 order per hari.
  if v_mitra.is_probation then
    select is_light into v_ringan from public.service_catalog where id = v_order.package_id;
    if not coalesce(v_ringan, false) then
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
  if coalesce(p_proof_photo_path, '') = '' then
    raise exception 'Foto bukti pekerjaan wajib diunggah.' using errcode = '22023';
  end if;
  if v_order.service_type = 'routine' and not v_order.needs_towing and p_odometer_km is null then
    raise exception 'Isi odometer (km) untuk Servis Berkala.' using errcode = '22023';
  end if;

  if v_order.needs_towing then
    -- Order montir yang dieskalasi ke derek: harga = biaya diagnosa
    -- (Rp25.000 + Rp3.000 × jarak dibulatkan ke atas).
    v_harga := 25000 + 3000 * ceil(coalesce(v_order.distance_km, 0))::integer;
  else
    if p_final_price is null or p_final_price <= 0 then
      raise exception 'Isi harga final.' using errcode = '22023';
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
  v_alasan text := nullif(trim(coalesce(p_reason, '')), '');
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
      towing_address     = nullif(trim(coalesce(p_address, '')), ''),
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
  v_note  text := nullif(trim(coalesce(p_note, '')), '');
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
    and p.partner_type <> 'towing'
    and p_vehicle_type = any (p.vehicle_types)
    and (p_catalog_id is null or exists (
          select 1 from public.partner_services ps
          where ps.partner_id = p.id and ps.catalog_id = p_catalog_id))
    and public.haversine_km(p_lat, p_lng, pp.lat, pp.lng) * 1.3 <= p.service_radius_km
  order by distance_km, p.rating_avg desc;
$$;

-- 8.2 Alat demo: memindahkan semua mitra contoh (is_demo) ke sebaran acak
--     0,5–3 km dari posisi pemanggil, supaya demo bisa di mana saja.
--     Hanya untuk akun demo. Mengembalikan jumlah mitra yang dipindah.
--     (M7 menambahkan pemindahan koordinat dealer.)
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
        and public.can_see_open_order(service_type))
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
  public.can_see_open_order(public.service_type),
  public.haversine_km(double precision, double precision, double precision, double precision)
to authenticated, service_role;

-- Secara bawaan Postgres mengizinkan siapa saja menjalankan fungsi. Fungsi RPC
-- hanya untuk pengguna yang sudah login.

revoke execute on function
  public.accept_order(uuid),
  public.update_order_status(uuid, public.order_status, integer, text, integer),
  public.request_towing(uuid, text, double precision, double precision, text),
  public.respond_towing(uuid, boolean),
  public.cancel_order(uuid, text),
  public.pay_order(uuid, public.payment_method),
  public.send_message(uuid, uuid, text, text),
  public.mark_messages_read(uuid),
  public.nearby_partners(double precision, double precision, public.vehicle_type, uuid),
  public.demo_place_near_me(double precision, double precision)
from public, anon;

grant execute on function
  public.accept_order(uuid),
  public.update_order_status(uuid, public.order_status, integer, text, integer),
  public.request_towing(uuid, text, double precision, double precision, text),
  public.respond_towing(uuid, boolean),
  public.cancel_order(uuid, text),
  public.pay_order(uuid, public.payment_method),
  public.send_message(uuid, uuid, text, text),
  public.mark_messages_read(uuid),
  public.nearby_partners(double precision, double precision, public.vehicle_type, uuid),
  public.demo_place_near_me(double precision, double precision)
to authenticated;

-- Fungsi trigger tidak untuk dipanggil langsung.
revoke execute on function
  public.handle_new_user(),
  public.guard_profile_update(),
  public.prepare_new_order(),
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
-- (Bucket partner-docs ditambahkan di M6 bersama pendaftaran mitra.)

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
