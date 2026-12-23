-- Mitra favorit: ikon hati di Pilih Mitra & Riwayat, daftar di tab Akun.
--
-- Untuk proyek Supabase yang SUDAH menjalankan 2026-12-23_pengingat_servis.sql.
-- Proyek baru cukup memakai schema.sql + seed.sql. Aman dijalankan ulang.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama dengan schema.sql bagian 17.

-- 17. Mitra favorit
-- -----------------------------------------------------------------------------
-- Pelanggan menandai mitra langganannya dengan ikon hati (layar 14 dan 16).
-- Favorit tidak mengubah pencarian: Darurat dan Derek tetap dikirim ke mitra
-- terdekat; di Servis Berkala pelanggan sendiri yang memilih mitranya.

create table if not exists public.favorites (
  customer_id uuid not null references public.profiles (id) on delete cascade,
  partner_id  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (customer_id, partner_id)
);

create index if not exists favorites_partner_idx on public.favorites (partner_id);

-- Menandai (true) atau melepas (false). Aman dipanggil berulang.
create or replace function public.set_favorite(p_partner_id uuid, p_favorite boolean)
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
  from public.favorites f
  join public.profiles p on p.id = f.partner_id
  where f.customer_id = auth.uid()
  order by f.created_at desc, p.full_name;
$$;

alter table public.favorites enable row level security;

drop policy if exists "favorit: pemilik atau admin boleh baca" on public.favorites;
create policy "favorit: pemilik atau admin boleh baca"
  on public.favorites for select to authenticated
  using (customer_id = auth.uid() or public.is_admin());

revoke all on public.favorites from anon, authenticated;
grant select on public.favorites to authenticated;
grant all on public.favorites to service_role;

revoke execute on function public.set_favorite(uuid, boolean), public.my_favorites() from public, anon;
grant execute on function public.set_favorite(uuid, boolean), public.my_favorites() to authenticated;

notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
