-- Perbaikan hasil audit: satu order langsung per mitra, mitra yang sudah
-- menutup aplikasi tidak ditawarkan, dan batas wajar harga final & odometer.
--
-- Untuk proyek Supabase yang SUDAH menjalankan 2026-12-23_alamat_kontak_darurat.sql.
-- Proyek baru cukup memakai schema.sql + seed.sql. Aman dijalankan ulang; hanya
-- mengganti isi 4 fungsi, tidak mengubah tabel atau data.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama dengan schema.sql bagian 7.1, 7.2, 8.1, dan 17.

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
  if coalesce(p_proof_photo_path, '') = '' then
    raise exception 'Foto bukti pekerjaan wajib diunggah.' using errcode = '22023';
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

create or replace function public.nearby_partners(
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

create or replace function public.my_favorites()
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

notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
