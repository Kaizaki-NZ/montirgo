-- Chat per order antara pelanggan dan mitranya.
--
-- Untuk proyek Supabase yang SUDAH memakai schema.sql versi sebelumnya (dan
-- migrasi 2026-12-22_eskalasi_derek.sql). Proyek baru cukup memakai schema.sql.
-- Aman dijalankan ulang dan tidak menghapus data.
-- Cara: SQL Editor -> New query -> tempel seluruh isi file ini -> Run.
-- Isinya sama persis dengan yang ada di schema.sql.

-- 2.9 messages: chat per order antara pelanggan dan mitranya. partner_id =
--     mitra saat pesan dikirim: bila mitra membatalkan dan order diambil mitra
--     lain, mitra baru tidak bisa membaca percakapan sebelumnya.
create table if not exists public.messages (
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

create index if not exists messages_order_idx on public.messages (order_id, created_at);
create index if not exists messages_belum_dibaca_idx on public.messages (order_id) where read_at is null;

-- 7.5 Chat per order. Hanya pelanggan dan mitra order itu, dan hanya selama
--     order ditangani. p_id dibuat aplikasi: mengirim ulang pesan yang sama
--     (mis. setelah koneksi putus) tidak membuat pesan ganda.
create or replace function public.send_message(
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
create or replace function public.mark_messages_read(p_order_id uuid)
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

alter table public.messages enable row level security;

-- Hanya baca. Mengirim dan menandai dibaca lewat RPC di atas.
drop policy if exists "chat: pelanggan, mitra percakapan itu, atau admin boleh baca" on public.messages;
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

revoke all on public.messages from anon, authenticated;
grant select on public.messages to authenticated;
grant all on public.messages to service_role;

revoke execute on function
  public.send_message(uuid, uuid, text, text),
  public.mark_messages_read(uuid)
from public, anon;
grant execute on function
  public.send_message(uuid, uuid, text, text),
  public.mark_messages_read(uuid)
to authenticated;

-- Realtime: pesan baru langsung muncul di HP lawan bicara.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public'
                       and tablename = 'messages') then
    alter publication supabase_realtime add table public.messages;
  end if;
end;
$$;

-- Aplikasi (PostgREST) langsung mengenali tabel & fungsi baru.
notify pgrst, 'reload schema';

select 'MIGRASI BERHASIL' as hasil;
