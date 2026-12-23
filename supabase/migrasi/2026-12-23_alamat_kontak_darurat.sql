-- Alamat tersimpan (pilihan cepat di Pilih Lokasi) dan kontak darurat (SOS).
--
-- Untuk proyek Supabase yang SUDAH menjalankan 2026-12-23_mitra_favorit.sql.
-- Proyek baru cukup memakai schema.sql + seed.sql. Aman dijalankan ulang.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama dengan schema.sql bagian 18.

-- 18. Alamat tersimpan dan kontak darurat
-- -----------------------------------------------------------------------------
-- Alamat dipakai sebagai pilihan cepat di layar Pilih Lokasi; kontak darurat
-- tampil di tombol SOS (layar 15). Isinya pribadi: hanya pemilik yang bisa
-- membaca dan mengubah, admin pun tidak.

create table if not exists public.saved_addresses (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  label      text not null check (char_length(trim(label)) between 1 and 30),
  address    text check (char_length(address) <= 200),
  lat        double precision not null check (lat between -90 and 90),
  lng        double precision not null check (lng between -180 and 180),
  created_at timestamptz not null default now()
);

create index if not exists saved_addresses_user_idx on public.saved_addresses (user_id);

create table if not exists public.emergency_contacts (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  name       text not null check (char_length(trim(name)) between 1 and 40),
  phone      text not null check (phone ~ '^(08|\+628)[0-9]{8,12}$'),
  created_at timestamptz not null default now()
);

create index if not exists emergency_contacts_user_idx on public.emergency_contacts (user_id);

-- Batas jumlah per pengguna: 10 alamat, 3 kontak darurat.
create or replace function public.batasi_data_pribadi()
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

drop trigger if exists saved_addresses_batas on public.saved_addresses;
create trigger saved_addresses_batas
  before insert on public.saved_addresses
  for each row execute function public.batasi_data_pribadi();

drop trigger if exists emergency_contacts_batas on public.emergency_contacts;
create trigger emergency_contacts_batas
  before insert on public.emergency_contacts
  for each row execute function public.batasi_data_pribadi();

alter table public.saved_addresses    enable row level security;
alter table public.emergency_contacts enable row level security;

drop policy if exists "alamat tersimpan: hanya pemilik" on public.saved_addresses;
create policy "alamat tersimpan: hanya pemilik"
  on public.saved_addresses for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "kontak darurat: hanya pemilik" on public.emergency_contacts;
create policy "kontak darurat: hanya pemilik"
  on public.emergency_contacts for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

revoke all on public.saved_addresses, public.emergency_contacts from anon, authenticated;
grant select, insert, update, delete on public.saved_addresses, public.emergency_contacts to authenticated;
grant all on public.saved_addresses, public.emergency_contacts to service_role;

revoke execute on function public.batasi_data_pribadi() from public, anon, authenticated;

notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
