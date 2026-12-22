-- Eskalasi ke derek: mitra menyarankan derek, pelanggan menyetujui atau menolak.
--
-- Untuk proyek Supabase yang SUDAH memakai schema.sql versi sebelumnya (dan
-- migrasi 2026-12-22_bayar_di_awal.sql). Proyek baru cukup memakai schema.sql.
-- Aman dijalankan ulang dan tidak menghapus data.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isi fungsi di bawah sama persis dengan yang ada di schema.sql.

alter table public.orders
  add column if not exists towing_reason      text,
  add column if not exists towing_lat         double precision,
  add column if not exists towing_lng         double precision,
  add column if not exists towing_address     text,
  add column if not exists towing_answered_at timestamptz;

create or replace function public.prepare_new_order()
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

create or replace function public.respond_towing(p_order_id uuid, p_agree boolean)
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

revoke execute on function
  public.request_towing(uuid, text, double precision, double precision, text),
  public.respond_towing(uuid, boolean)
from public, anon;
grant execute on function
  public.request_towing(uuid, text, double precision, double precision, text),
  public.respond_towing(uuid, boolean)
to authenticated;

-- Aplikasi (PostgREST) langsung mengenali kolom & fungsi baru.
notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
