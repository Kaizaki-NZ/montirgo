-- Bayar di awal: metode dipilih saat memesan, dana digital ditahan dulu.
--
-- Untuk proyek Supabase yang SUDAH memakai schema.sql versi sebelumnya. Proyek
-- baru cukup memakai schema.sql. Aman dijalankan ulang dan tidak menghapus data.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isi fungsi di bawah sama persis dengan yang ada di schema.sql.

alter type public.payment_status add value if not exists 'held'     before 'paid';
alter type public.payment_status add value if not exists 'refunded' after 'paid';

alter table public.orders add column if not exists held_amount integer;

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
  new.needs_towing      := false;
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
  if coalesce(p_proof_photo_path, '') = '' then
    raise exception 'Foto bukti pekerjaan wajib diunggah.' using errcode = '22023';
  end if;
  if v_order.service_type = 'routine' and p_odometer_km is null then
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

create or replace function public.cancel_order(p_order_id uuid, p_note text default null)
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

create or replace function public.pay_order(p_order_id uuid, p_method public.payment_method)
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

-- Aplikasi (PostgREST) langsung mengenali kolom baru.
notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
