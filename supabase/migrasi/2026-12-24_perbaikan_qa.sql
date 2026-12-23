-- Perbaikan hasil QA: harga dihitung server dan harga final yang melonjak harus
-- disetujui pelanggan, isian order divalidasi, foto bukti harus benar-benar ada,
-- mitra hanya melihat order di radiusnya, nomor HP lawan order tidak terbuka
-- selamanya, dan akun bisa dihapus.
--
-- Untuk proyek Supabase yang SUDAH menjalankan 2026-12-23_perbaikan_audit.sql.
-- Proyek baru cukup memakai schema.sql + seed.sql. Aman dijalankan ulang; data
-- yang ada tidak dihapus. Batas isian memakai "not valid": hanya berlaku untuk
-- baris baru atau yang diubah.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama dengan schema.sql.

-- 1. Kolom baru dan batas isian -------------------------------------------------
alter table public.profiles
  add column if not exists consent_version text,
  add column if not exists consent_at      timestamptz,
  add column if not exists deleted_at      timestamptz;
alter table public.orders
  add column if not exists proposed_price integer,
  add column if not exists price_reason   text,
  add column if not exists price_status   text
    check (price_status in ('pending', 'approved', 'rejected')),
  add column if not exists customer_name  text,
  add column if not exists partner_name   text;

alter table public.profiles drop constraint if exists profiles_isi_wajar;
alter table public.profiles add constraint profiles_isi_wajar
    check (char_length(full_name) <= 100 and phone ~ '^[+0-9 -]{0,20}$'
    and char_length(avatar_url) <= 500) not valid;

alter table public.vehicles drop constraint if exists vehicles_isi_wajar;
alter table public.vehicles add constraint vehicles_isi_wajar
    check (char_length(brand) <= 60 and char_length(model) <= 60
    and char_length(plate_number) <= 20) not valid;

alter table public.orders drop constraint if exists orders_lokasi_wajar;
alter table public.orders add constraint orders_lokasi_wajar
    check (pickup_lat between -90 and 90 and pickup_lng between -180 and 180
    and dropoff_lat between -90 and 90 and dropoff_lng between -180 and 180
    and distance_km >= 0) not valid;

alter table public.partner_applications drop constraint if exists partner_applications_isi_wajar;
alter table public.partner_applications add constraint partner_applications_isi_wajar
    check (char_length(consent_version) <= 20 and cardinality(tools) <= 50
    and char_length(reference_name) <= 100 and char_length(reference_phone) <= 20
    and char_length(business_name) <= 100 and char_length(business_address) <= 300
    and char_length(mechanic_name) <= 100) not valid;

alter table public.reviews drop constraint if exists reviews_comment_check;
alter table public.reviews add constraint reviews_comment_check
    check (char_length(comment) <= 500) not valid;

-- 2. Fungsi bantu dan siapa yang melihat apa --------------------------------------
create or replace function public.shares_order_with(p_profile_id uuid)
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

create or replace function public.price_limit(p_estimate integer)
returns integer
language sql immutable set search_path = ''
as $$
  select greatest(ceil(p_estimate * 1.5)::integer, p_estimate + 50000);
$$;

-- Versi baru can_see_open_order juga memeriksa radius dan jenis kendaraan.
create or replace function public.can_see_open_order(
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

drop policy if exists "order: pihak terkait, order terbuka yang cocok, atau admin" on public.orders;
create policy "order: pihak terkait, order terbuka yang cocok, atau admin"
  on public.orders for select to authenticated
  using (
    customer_id = auth.uid()
    or partner_id = auth.uid()
    or (status = 'searching' and partner_id is null and search_expires_at > now()
        and public.can_see_open_order(service_type, package_id, pickup_lat, pickup_lng))
    or public.is_admin()
  );

drop function if exists public.can_see_open_order(public.service_type);

-- 3. Profil baru ------------------------------------------------------------------
create or replace function public.handle_new_user()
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

create or replace function public.guard_profile_update()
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

-- 4. Order baru -------------------------------------------------------------------
create or replace function public.partner_distance_km(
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

create or replace function public.prepare_new_order()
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

create or replace function public.fill_order_names()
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

drop trigger if exists orders_tulis_nama on public.orders;
create trigger orders_tulis_nama before insert or update of partner_id on public.orders
  for each row execute function public.fill_order_names();

-- Nama untuk order yang sudah ada. updated_at sengaja tidak ikut berubah.
alter table public.orders disable trigger orders_set_updated_at;
update public.orders o
set customer_name = c.full_name, partner_name = m.full_name
from public.profiles c, public.profiles m
where c.id = o.customer_id and m.id = o.partner_id and o.partner_name is null;
alter table public.orders enable trigger orders_set_updated_at;

-- 5. Perjalanan order ---------------------------------------------------------------
create or replace function public.accept_order(p_order_id uuid)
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

create or replace function public.update_order_status(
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

create or replace function public.request_towing(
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

create or replace function public.propose_price(p_order_id uuid, p_price integer, p_reason text)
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

create or replace function public.respond_price(p_order_id uuid, p_agree boolean)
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

create or replace function public.cancel_order(p_order_id uuid, p_note text default null)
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

-- 6. Foto ---------------------------------------------------------------------------
drop policy if exists "foto order: hapus foto sendiri setelah order berakhir" on storage.objects;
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

drop policy if exists "dokumen mitra: pemilik atau admin menghapus" on storage.objects;
create policy "dokumen mitra: pemilik atau admin menghapus"
  on storage.objects for delete to authenticated
  using (bucket_id = 'partner-docs'
         and (public.is_admin() or (storage.foldername(name))[1] = auth.uid()::text));

-- 7. Hapus akun ---------------------------------------------------------------------
-- profiles tidak lagi ikut terhapus otomatis bersama auth.users: trigger di
-- bawah yang menghapus data pribadi dan menyamarkan catatan transaksi.
alter table public.profiles drop constraint if exists profiles_id_fkey;

create or replace function public.anonymize_user(p_user_id uuid)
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

create or replace function public.on_auth_user_deleted()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.anonymize_user(old.id);
  return old;
end;
$$;

create or replace function public.delete_account_blocker()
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

create or replace function public.delete_my_account()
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

drop trigger if exists on_auth_user_deleted on auth.users;
create trigger on_auth_user_deleted
  after delete on auth.users
  for each row execute function public.on_auth_user_deleted();

-- 8. Hak akses ------------------------------------------------------------------------
revoke execute on function
  public.propose_price(uuid, integer, text),
  public.respond_price(uuid, boolean),
  public.partner_distance_km(double precision, double precision, uuid, uuid),
  public.delete_account_blocker(),
  public.delete_my_account()
from public, anon;
grant execute on function
  public.can_see_open_order(public.service_type, uuid, double precision, double precision),
  public.price_limit(integer),
  public.propose_price(uuid, integer, text),
  public.respond_price(uuid, boolean),
  public.partner_distance_km(double precision, double precision, uuid, uuid),
  public.delete_account_blocker(),
  public.delete_my_account()
to authenticated;
revoke execute on function
  public.fill_order_names(),
  public.anonymize_user(uuid),
  public.on_auth_user_deleted()
from public, anon, authenticated;

notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
