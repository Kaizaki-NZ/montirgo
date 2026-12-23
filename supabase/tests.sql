-- =============================================================================
-- MontirGo — uji aturan database (M1)
-- =============================================================================
-- Jalankan SETELAH schema.sql dan seed.sql. Semua tes berjalan di dalam satu
-- transaksi yang di-ROLLBACK di akhir, jadi tidak meninggalkan data apa pun.
-- Aman dijalankan berulang kali, juga di proyek Supabase yang dipakai demo.
--
-- Hasil: setiap tes mencetak NOTICE "LULUS: ...". Bila ada yang gagal, skrip
-- berhenti dengan error "GAGAL: ..." dan baris terakhir tidak tercapai.
-- Baris terakhir yang diharapkan: SEMUA TES LULUS.
--
-- Cara kerja: tes "menyamar" sebagai pengguna tertentu dengan mengisi
-- request.jwt.claims (seperti yang dilakukan Supabase untuk setiap request
-- aplikasi) lalu berpindah ke role database 'authenticated'. Dengan begitu
-- RLS, trigger, dan RPC diuji persis seperti saat dipanggil dari aplikasi.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 0. Fungsi bantu tes (sementara, hilang setelah skrip selesai)
-- -----------------------------------------------------------------------------

-- UUID akun dari seed.sql.
create function pg_temp.u(p_nama text) returns uuid language sql immutable as $$
  select case p_nama
    when 'rina'   then '00000000-0000-4000-a000-000000000001'  -- Demo Pelanggan
    when 'budi'   then '00000000-0000-4000-a000-000000000002'  -- Demo Mitra (montir)
    when 'agus'   then '00000000-0000-4000-a000-000000000003'  -- Demo Derek
    when 'admin'  then '00000000-0000-4000-a000-000000000004'
    when 'dedi'   then '00000000-0000-4000-a000-000000000005'  -- mitra belum terverifikasi
    when 'slamet' then '00000000-0000-4000-a000-000000000011'  -- montir motor
    when 'joko'   then '00000000-0000-4000-a000-000000000012'  -- bengkel
    when 'hendra' then '00000000-0000-4000-a000-000000000013'  -- montir mobil
    when 'sari'   then '00000000-0000-4000-a000-000000000099'  -- pelanggan lain (dibuat di tes)
  end::uuid
$$;

-- Masuk sebagai pengguna tertentu (seperti request dari aplikasi).
create function pg_temp.masuk(p_nama text) returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', pg_temp.u(p_nama)::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.u(p_nama), 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end;
$$;

-- Kembali menjadi pemilik database (untuk menyiapkan data tes).
create function pg_temp.keluar() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
end;
$$;

-- Simpan & ambil id order yang dibuat selama tes.
create function pg_temp.simpan(p_nama text, p_id uuid) returns void language sql as $$
  select set_config('tes.' || p_nama, p_id::text, true);
$$;
create function pg_temp.id(p_nama text) returns uuid language sql stable as $$
  select current_setting('tes.' || p_nama)::uuid;
$$;

create function pg_temp.paket(p_nama text) returns uuid language sql stable as $$
  select id from public.service_catalog where name = p_nama;
$$;

-- Pernyataan harus bernilai benar.
create function pg_temp.cek(p_kondisi boolean, p_nama text) returns void language plpgsql as $$
begin
  if p_kondisi is distinct from true then
    raise exception 'GAGAL: %', p_nama;
  end if;
  raise notice 'LULUS: %', p_nama;
end;
$$;

-- Perintah harus DITOLAK dengan pesan yang memuat teks tertentu.
create function pg_temp.harus_gagal(p_perintah text, p_pesan text, p_nama text)
returns void language plpgsql as $$
declare
  v_error text;
begin
  begin
    execute p_perintah;
  exception when others then
    v_error := sqlerrm;
  end;
  if v_error is null then
    raise exception 'GAGAL: % (perintah tidak ditolak)', p_nama;
  elsif v_error not ilike '%' || p_pesan || '%' then
    raise exception 'GAGAL: % (ditolak dengan pesan lain: %)', p_nama, v_error;
  end if;
  raise notice 'LULUS: % (ditolak: %)', p_nama, v_error;
end;
$$;

-- Pelanggan yang sedang login membuat order. Darurat: tanpa mitra.
create function pg_temp.buat_order(p_simpan text, p_paket text, p_mitra uuid default null)
returns void language plpgsql as $$
declare
  v_id   uuid;
  v_tipe public.service_type;
begin
  select service_type into v_tipe from public.service_catalog where name = p_paket;
  insert into public.orders (customer_id, partner_id, service_type, package_id,
                             pickup_lat, pickup_lng, pickup_address, dropoff_lat, dropoff_lng,
                             distance_km, estimated_price, scheduled_at)
  values (auth.uid(), p_mitra, v_tipe, pg_temp.paket(p_paket),
          -7.7830, 110.3700, 'Jl. Kaliurang Km 5',
          case when v_tipe = 'towing' then -7.7600 end,
          case when v_tipe = 'towing' then 110.3800 end,
          1.6, 31000,
          case when v_tipe = 'routine' then now() + interval '1 day' end)
  returning id into v_id;
  perform pg_temp.simpan(p_simpan, v_id);
end;
$$;

-- Mengunggah foto bukti ke folder order, mengembalikan path-nya.
create function pg_temp.bukti(p_order text) returns text language plpgsql as $$
declare
  v_path text := pg_temp.id(p_order)::text || '/proof-1.jpg';
begin
  if not exists (select 1 from storage.objects where bucket_id = 'order-photos' and name = v_path) then
    insert into storage.objects (bucket_id, name) values ('order-photos', v_path);
  end if;
  return v_path;
end;
$$;

-- Order darurat Rina yang disisipkan pemilik database: melewati aturan "satu
-- Darurat/Derek berjalan per pelanggan" untuk tes yang butuh beberapa order.
create function pg_temp.sisipkan(p_simpan text, p_paket text) returns void language plpgsql as $$
declare
  v_id uuid;
begin
  insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng,
                             distance_km, estimated_price, payment_method)
  values (pg_temp.u('rina'), 'emergency', pg_temp.paket(p_paket), -7.7830, 110.3700, 1.6, 31000, 'cash')
  returning id into v_id;
  perform pg_temp.simpan(p_simpan, v_id);
end;
$$;

-- Berapa order dengan id ini yang terlihat oleh pengguna yang login?
create function pg_temp.terlihat(p_order text) returns integer language sql stable as $$
  select count(*)::integer from public.orders where id = pg_temp.id(p_order);
$$;

create function pg_temp.status(p_order text) returns public.order_status language sql stable as $$
  select status from public.orders where id = pg_temp.id(p_order);
$$;


-- -----------------------------------------------------------------------------
-- 1. Akun baru & profil
-- -----------------------------------------------------------------------------
-- Pendaftar yang mencoba memilih peran admin tetap menjadi pelanggan.
insert into auth.users (id, email, raw_user_meta_data)
values (pg_temp.u('sari'), 'sari@montirgo.test', '{"full_name": "Sari", "role": "admin"}');
select pg_temp.cek(
  (select role = 'customer' from public.profiles where id = pg_temp.u('sari')),
  'daftar dengan role admin tetap jadi customer');

insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-4000-a000-000000000098', 'mitra.tes@montirgo.test',
        '{"full_name": "Mitra Tes", "role": "partner", "partner_type": "bengkel"}');
select pg_temp.cek(
  (select partner_type = 'bengkel' and verification_status = 'draft'
   from public.profiles where id = '00000000-0000-4000-a000-000000000098'),
  'daftar sebagai mitra bengkel → status draft');

select pg_temp.masuk('dedi');
select pg_temp.harus_gagal(
  $$update public.profiles set is_online = true where id = auth.uid()$$,
  'belum terverifikasi', 'mitra belum terverifikasi tidak bisa online');
select pg_temp.harus_gagal(
  $$update public.profiles set verification_status = 'verified' where id = auth.uid()$$,
  'hanya bisa diubah admin', 'mitra tidak bisa memverifikasi dirinya sendiri');

select pg_temp.masuk('rina');
select pg_temp.harus_gagal(
  $$update public.profiles set role = 'admin' where id = auth.uid()$$,
  'hanya bisa diubah admin', 'pelanggan tidak bisa menjadikan dirinya admin');
select pg_temp.harus_gagal(
  $$update public.profiles set rating_avg = 5 where id = auth.uid()$$,
  'hanya bisa diubah admin', 'rating tidak bisa diubah langsung');

update public.profiles set full_name = 'Rina W.' where id = auth.uid();
select pg_temp.cek(
  (select full_name = 'Rina W.' from public.profiles where id = auth.uid()),
  'pelanggan bisa mengubah namanya sendiri');

select pg_temp.cek(
  (select count(*) = 0 from public.profiles where id = pg_temp.u('slamet')),
  'pelanggan tidak bisa membaca profil (dan nomor HP) mitra yang bukan mitranya');
select pg_temp.cek(
  (select count(*) = 1 from public.profiles where id = pg_temp.u('budi')),
  'pelanggan bisa membaca profil mitra yang pernah menangani ordernya');

select pg_temp.masuk('admin');
update public.profiles set verification_status = 'verified' where id = pg_temp.u('dedi');
select pg_temp.masuk('dedi');
update public.profiles set is_online = true where id = auth.uid();
select pg_temp.cek(
  (select is_online from public.profiles where id = auth.uid()),
  'setelah admin memverifikasi, mitra bisa online');


-- -----------------------------------------------------------------------------
-- 2. Membuat order darurat
-- -----------------------------------------------------------------------------
select pg_temp.masuk('rina');

-- Aplikasi yang dimodifikasi mencoba langsung menetapkan mitra & status selesai.
insert into public.orders (customer_id, partner_id, service_type, package_id, status,
                           pickup_lat, pickup_lng, final_price, payment_status)
values (auth.uid(), pg_temp.u('slamet'), 'emergency', pg_temp.paket('Ban bocor (motor)'),
        'completed', -7.7830, 110.3700, 1, 'paid')
returning pg_temp.simpan('darurat', id);

select pg_temp.cek(
  (select status = 'searching' and partner_id is null and final_price is null
          and payment_method = 'cash' and payment_status = 'unpaid' and held_amount is null
          and search_expires_at = now() + interval '3 minutes'
   from public.orders where id = pg_temp.id('darurat')),
  'order baru selalu mulai dari searching, tanpa mitra, batas cari 3 menit');

select pg_temp.harus_gagal(
  $$insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng)
    values (auth.uid(), 'emergency', pg_temp.paket('Ganti oli (motor)'), -7.78, 110.37)$$,
  'tidak cocok', 'paket harus sesuai jenis layanan');

select pg_temp.harus_gagal(
  format($$insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng)
           values (%L, 'emergency', pg_temp.paket('Ban bocor (motor)'), -7.78, 110.37)$$,
         pg_temp.u('sari')),
  'row-level security', 'pelanggan tidak bisa membuat order atas nama orang lain');

select pg_temp.masuk('budi');
select pg_temp.harus_gagal(
  $$insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng)
    values (auth.uid(), 'emergency', pg_temp.paket('Ban bocor (motor)'), -7.78, 110.37)$$,
  'row-level security', 'mitra tidak bisa membuat order');


-- -----------------------------------------------------------------------------
-- 3. Siapa yang melihat order 'searching'
-- -----------------------------------------------------------------------------
select pg_temp.masuk('budi');
select pg_temp.cek(pg_temp.terlihat('darurat') = 1, 'mitra montir online melihat order darurat');

select pg_temp.masuk('agus');
select pg_temp.cek(pg_temp.terlihat('darurat') = 0, 'mitra derek tidak melihat order darurat');

select pg_temp.masuk('sari');
select pg_temp.cek(pg_temp.terlihat('darurat') = 0, 'pelanggan lain tidak melihat order');

select pg_temp.masuk('slamet');
update public.profiles set is_online = false where id = auth.uid();
select pg_temp.cek(pg_temp.terlihat('darurat') = 0, 'mitra yang offline tidak melihat order');
update public.profiles set is_online = true where id = auth.uid();
select pg_temp.cek(pg_temp.terlihat('darurat') = 1, 'mitra kembali online melihat order lagi');


-- -----------------------------------------------------------------------------
-- 4. Tabel orders tidak bisa diubah langsung (harus lewat RPC)
-- -----------------------------------------------------------------------------
select pg_temp.masuk('rina');
update public.orders set status = 'completed' where id = pg_temp.id('darurat');
select pg_temp.cek(pg_temp.status('darurat') = 'searching',
  'pelanggan tidak bisa mengubah status order langsung');

select pg_temp.masuk('budi');
update public.orders set partner_id = auth.uid(), status = 'accepted' where id = pg_temp.id('darurat');
delete from public.orders where id = pg_temp.id('darurat');
select pg_temp.cek(pg_temp.status('darurat') = 'searching',
  'mitra tidak bisa mengambil atau menghapus order tanpa RPC');


-- -----------------------------------------------------------------------------
-- 5. Menerima order: yang pertama menang
-- -----------------------------------------------------------------------------
select pg_temp.masuk('agus');
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('darurat')),
  'bukan untuk tipe mitra', 'mitra derek tidak bisa menerima order darurat');

select pg_temp.masuk('budi');
select pg_temp.cek(
  (select status = 'accepted' and partner_id = pg_temp.u('budi')
   from public.accept_order(pg_temp.id('darurat'))),
  'mitra pertama berhasil menerima order');

select pg_temp.masuk('slamet');
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('darurat')),
  'sudah diambil mitra lain', 'mitra kedua ditolak: order sudah diambil');
select pg_temp.cek(pg_temp.terlihat('darurat') = 0,
  'order yang sudah diterima hilang dari daftar mitra lain');

select pg_temp.masuk('budi');
select pg_temp.cek(
  (select count(*) = 1 from public.profiles where id = pg_temp.u('rina')),
  'mitra bisa membaca profil pelanggan ordernya');


-- -----------------------------------------------------------------------------
-- 6. Perjalanan order sampai selesai, lokasi, bayar, ulasan
-- -----------------------------------------------------------------------------
select pg_temp.masuk('budi');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'in_progress')$$, pg_temp.id('darurat')),
  'tidak bisa diubah', 'status tidak boleh melompat (accepted → in_progress)');

select pg_temp.masuk('slamet');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'on_the_way')$$, pg_temp.id('darurat')),
  'tidak ditemukan', 'mitra lain tidak bisa mengubah status order');

select pg_temp.masuk('budi');
select public.update_order_status(pg_temp.id('darurat'), 'on_the_way');
insert into public.partner_locations (order_id, partner_id, lat, lng)
values (pg_temp.id('darurat'), auth.uid(), -7.7800, 110.3680);
select pg_temp.cek(pg_temp.status('darurat') = 'on_the_way', 'mitra berangkat (on_the_way)');

select pg_temp.masuk('rina');
select pg_temp.cek(
  (select count(*) = 1 from public.partner_locations where order_id = pg_temp.id('darurat')),
  'pelanggan melihat posisi mitra untuk ordernya');
select pg_temp.cek(
  (select count(*) = 0 from public.partner_presence),
  'pelanggan tidak bisa membaca partner_presence (posisi semua mitra)');

select pg_temp.masuk('sari');
select pg_temp.cek(
  (select count(*) = 0 from public.partner_locations),
  'pelanggan lain tidak melihat posisi mitra');

select pg_temp.masuk('slamet');
select pg_temp.harus_gagal(
  format($$insert into public.partner_locations (order_id, partner_id, lat, lng)
           values (%L, auth.uid(), 0, 0)$$, pg_temp.id('darurat')),
  'row-level security', 'mitra lain tidak bisa mengirim posisi untuk order ini');
select pg_temp.cek(
  (select count(*) = 1 from public.partner_presence),
  'mitra hanya melihat baris partner_presence miliknya');

select pg_temp.masuk('budi');
select public.update_order_status(pg_temp.id('darurat'), 'in_progress');

select pg_temp.masuk('rina');
select pg_temp.harus_gagal(
  format($$select public.cancel_order(%L, 'berubah pikiran')$$, pg_temp.id('darurat')),
  'tidak bisa dibatalkan', 'pelanggan tidak bisa batal saat in_progress');

select pg_temp.masuk('budi');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 35000)$$, pg_temp.id('darurat')),
  'Foto bukti', 'selesai wajib foto bukti');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', null, pg_temp.bukti('darurat'))$$, pg_temp.id('darurat')),
  'harga final', 'selesai wajib harga final');

select pg_temp.cek(
  (select final_price = 35000 and platform_fee = 3500 and partner_earning = 31500
          and completed_at is not null and payment_status = 'paid'
   from public.update_order_status(pg_temp.id('darurat'), 'completed', 35000,
                                   pg_temp.bukti('darurat'))),
  'selesai: potongan 10% dihitung otomatis, tunai dianggap diterima mitra');

select pg_temp.masuk('rina');
select pg_temp.cek(
  (select count(*) = 0 from public.partner_locations where order_id = pg_temp.id('darurat')),
  'posisi mitra dihapus setelah order selesai');

select pg_temp.masuk('slamet');
select pg_temp.harus_gagal(
  format($$select public.pay_order(%L, 'cash')$$, pg_temp.id('darurat')),
  'tidak bisa dibayar', 'orang lain tidak bisa membayar order ini');

select pg_temp.masuk('rina');
select pg_temp.harus_gagal(
  format($$select public.pay_order(%L, 'cash')$$, pg_temp.id('darurat')),
  'tidak bisa dibayar', 'order yang sudah lunas tidak bisa dibayar lagi');

insert into public.reviews (order_id, customer_id, partner_id, rating, comment)
values (pg_temp.id('darurat'), auth.uid(), pg_temp.u('budi'), 5, 'Mantap');
select pg_temp.harus_gagal(
  format($$insert into public.reviews (order_id, customer_id, partner_id, rating)
           values (%L, auth.uid(), %L, 1)$$, pg_temp.id('darurat'), pg_temp.u('budi')),
  'duplicate key', 'ulasan hanya sekali per order');

select pg_temp.masuk('budi');
select pg_temp.cek(
  (select rating_count = 4 and rating_avg = 4.75 from public.profiles where id = auth.uid()),
  'rating mitra diperbarui otomatis (4 ulasan, rata-rata 4,75)');

select pg_temp.masuk('slamet');
select pg_temp.harus_gagal(
  format($$insert into public.reviews (order_id, customer_id, partner_id, rating)
           values (%L, %L, %L, 1)$$, pg_temp.id('darurat'), pg_temp.u('rina'), pg_temp.u('budi')),
  'row-level security', 'orang lain tidak bisa memberi ulasan');


-- -----------------------------------------------------------------------------
-- 7. Mitra membatalkan order darurat → muncul lagi untuk mitra lain
-- -----------------------------------------------------------------------------
select pg_temp.masuk('sari');
select pg_temp.buat_order('darurat2', 'Aki soak (motor)');

select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('darurat2'));
select pg_temp.harus_gagal(
  format('select public.cancel_order(%L)', pg_temp.id('darurat2')),
  'alasan', 'mitra wajib menulis alasan pembatalan');
select pg_temp.cek(
  (select status = 'searching' and partner_id is null
   from public.cancel_order(pg_temp.id('darurat2'), 'Ban motor saya bocor di jalan')),
  'mitra batal: order darurat kembali searching tanpa mitra');

select pg_temp.masuk('slamet');
select pg_temp.cek(pg_temp.terlihat('darurat2') = 1, 'order yang dibatalkan mitra terlihat mitra lain');
select pg_temp.cek(
  (select partner_id = pg_temp.u('slamet') from public.accept_order(pg_temp.id('darurat2'))),
  'mitra lain bisa menerimanya');


-- -----------------------------------------------------------------------------
-- 8. Pelanggan membatalkan & batas waktu mencari
-- -----------------------------------------------------------------------------
select pg_temp.masuk('rina');
select pg_temp.buat_order('batal', 'Ban bocor (mobil)');
select pg_temp.harus_gagal(
  format('select public.cancel_order(%L)', pg_temp.id('batal')),
  'alasan', 'pelanggan wajib menulis alasan bila masih dalam waktu mencari');
select pg_temp.cek(
  (select status = 'cancelled' and cancel_reason = 'customer' and cancel_note = 'Sudah ditolong teman'
   from public.cancel_order(pg_temp.id('batal'), 'Sudah ditolong teman')),
  'pelanggan membatalkan: cancelled, alasan customer');

select pg_temp.buat_order('kedaluwarsa', 'Ban bocor (motor)');
select pg_temp.keluar();
update public.orders set search_expires_at = now() - interval '1 second'
where id = pg_temp.id('kedaluwarsa');

select pg_temp.masuk('budi');
select pg_temp.cek(pg_temp.terlihat('kedaluwarsa') = 0, 'mitra tidak melihat order yang sudah kedaluwarsa');
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('kedaluwarsa')),
  'sudah diambil', 'order kedaluwarsa tidak bisa diterima');

select pg_temp.masuk('rina');
select pg_temp.cek(
  (select status = 'cancelled' and cancel_reason = 'no_partner'
   from public.cancel_order(pg_temp.id('kedaluwarsa'))),
  'waktu mencari habis: cancelled, alasan no_partner (tanpa perlu alasan)');


-- -----------------------------------------------------------------------------
-- 9. Servis Berkala ke mitra pilihan
-- -----------------------------------------------------------------------------
select pg_temp.masuk('rina');
select pg_temp.harus_gagal(
  $$select pg_temp.buat_order('x', 'Ganti oli (motor)')$$,
  'Pilih mitra', 'servis berkala wajib memilih mitra');
select pg_temp.harus_gagal(
  format($$select pg_temp.buat_order('x', 'Ganti oli (motor)', %L)$$, pg_temp.u('agus')),
  'Pilih mitra', 'servis berkala tidak bisa ke mitra derek');

select pg_temp.buat_order('berkala', 'Ganti oli (motor)', pg_temp.u('budi'));
select pg_temp.cek(
  (select search_expires_at = now() + interval '2 hours' from public.orders where id = pg_temp.id('berkala')),
  'servis berkala: batas tunggu mitra 2 jam');

select pg_temp.masuk('slamet');
select pg_temp.cek(pg_temp.terlihat('berkala') = 0, 'servis berkala tidak terlihat mitra lain');
select pg_temp.masuk('budi');
select pg_temp.cek(pg_temp.terlihat('berkala') = 1, 'servis berkala terlihat mitra pilihan');

select pg_temp.cek(
  (select status = 'cancelled' and cancel_reason = 'partner_declined'
   from public.cancel_order(pg_temp.id('berkala'), 'Jadwal penuh')),
  'mitra pilihan menolak: cancelled, alasan partner_declined');
select pg_temp.masuk('slamet');
select pg_temp.cek(pg_temp.terlihat('berkala') = 0, 'servis berkala yang ditolak tetap tidak terlihat mitra lain');

select pg_temp.masuk('rina');
select pg_temp.buat_order('berkala2', 'Ganti oli (motor)', pg_temp.u('budi'));
-- Dengan kendaraan, supaya pengingat servisnya ikut tercatat (bagian 16).
select pg_temp.keluar();
insert into public.vehicles (id, user_id, type, brand, model, plate_number)
values ('00000000-0000-4000-b000-000000000094', pg_temp.u('rina'), 'motor', 'Honda', 'Supra', 'AB 94 T');
update public.orders set vehicle_id = '00000000-0000-4000-b000-000000000094' where id = pg_temp.id('berkala2');
select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('berkala2'));
select public.update_order_status(pg_temp.id('berkala2'), 'on_the_way');
select public.update_order_status(pg_temp.id('berkala2'), 'in_progress');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 70000, pg_temp.bukti('berkala2'))$$, pg_temp.id('berkala2')),
  'odometer', 'servis berkala wajib odometer saat selesai');
select pg_temp.cek(
  (select odometer_km = 14450
   from public.update_order_status(pg_temp.id('berkala2'), 'completed', 70000, pg_temp.bukti('berkala2'), 14450)),
  'servis berkala selesai dengan odometer');


-- -----------------------------------------------------------------------------
-- 10. Masa percobaan mitra
-- -----------------------------------------------------------------------------
select pg_temp.keluar();
update public.profiles set is_probation = true where id = pg_temp.u('slamet');

select pg_temp.sisipkan('berat', 'Mogok / mesin mati (motor)');
select pg_temp.sisipkan('ringan2', 'Ban bocor (motor)');
select pg_temp.sisipkan('ringan3', 'Ban bocor (motor)');
select pg_temp.sisipkan('ringan4', 'Ban bocor (motor)');

select pg_temp.masuk('slamet');
-- Slamet sudah menerima 'darurat2' hari ini (bagian 7) dan belum selesai.
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('ringan2')),
  'Selesaikan dulu order', 'mitra tidak bisa menerima dua order langsung sekaligus');
select public.update_order_status(pg_temp.id('darurat2'), 'on_the_way');
select public.update_order_status(pg_temp.id('darurat2'), 'in_progress');
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('ringan2')),
  'Selesaikan dulu order', 'juga tidak bisa selagi mengerjakan');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 100000000, pg_temp.bukti('darurat2'))$$, pg_temp.id('darurat2')),
  'terlalu besar', 'harga final dibatasi di bawah Rp100 juta');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 90000, pg_temp.bukti('darurat2'), 2000001)$$, pg_temp.id('darurat2')),
  'tidak masuk akal', 'odometer dibatasi 2 juta km');
select public.update_order_status(pg_temp.id('darurat2'), 'completed', 80000, pg_temp.bukti('darurat2'));
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('berat')),
  'layanan ringan', 'masa percobaan: tidak bisa menerima layanan berat');
-- Order ke-2 dan ke-3 hari ini.
select public.accept_order(pg_temp.id('ringan2'));
select public.update_order_status(pg_temp.id('ringan2'), 'on_the_way');
select public.update_order_status(pg_temp.id('ringan2'), 'in_progress');
select public.update_order_status(pg_temp.id('ringan2'), 'completed', 30000, pg_temp.bukti('ringan2'));
select public.accept_order(pg_temp.id('ringan3'));
select public.update_order_status(pg_temp.id('ringan3'), 'on_the_way');
select public.update_order_status(pg_temp.id('ringan3'), 'in_progress');
select public.update_order_status(pg_temp.id('ringan3'), 'completed', 30000, pg_temp.bukti('ringan3'));
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('ringan4')),
  'Batas 3 order', 'masa percobaan: maksimal 3 order per hari');
select pg_temp.keluar();
update public.orders set status = 'cancelled' where id in (pg_temp.id('berat'), pg_temp.id('ringan4'));


-- -----------------------------------------------------------------------------
-- 11. Mitra terdekat & alat demo
-- -----------------------------------------------------------------------------
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select bool_or(id = pg_temp.u('budi')) and not bool_or(id = pg_temp.u('hendra'))
          and not bool_or(id = pg_temp.u('agus')) and bool_and(distance_km > 0)
   from public.nearby_partners(-7.7830, 110.3700, 'motor')),
  'nearby_partners: mitra motor terdekat, tanpa mitra mobil-saja & derek');
select pg_temp.cek(
  (select not (proargnames && array['lat', 'lng'])
   from pg_proc where oid = 'public.nearby_partners'::regproc),
  'nearby_partners tidak mengembalikan koordinat mitra');

-- Mitra bukan contoh yang aplikasinya sudah ditutup tidak ditawarkan.
select pg_temp.keluar();
update public.profiles set is_demo = false where id = pg_temp.u('budi');
update public.partner_presence set updated_at = now() - interval '20 minutes'
where partner_id = pg_temp.u('budi');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select not coalesce(bool_or(id = pg_temp.u('budi')), false)
   from public.nearby_partners(-7.7830, 110.3700, 'motor')),
  'nearby_partners: mitra yang posisinya basi tidak ditawarkan');
select pg_temp.keluar();
update public.partner_presence set updated_at = now() where partner_id = pg_temp.u('budi');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select bool_or(id = pg_temp.u('budi'))
   from public.nearby_partners(-7.7830, 110.3700, 'motor')),
  'nearby_partners: muncul lagi begitu posisinya terkirim');
select pg_temp.keluar();
update public.profiles set is_demo = true where id = pg_temp.u('budi');
select pg_temp.masuk('rina');

select pg_temp.cek(
  public.demo_place_near_me(-6.2000, 106.8166) >= 5,
  'demo_place_near_me memindahkan mitra contoh');
select pg_temp.keluar();
select pg_temp.cek(
  (select bool_and(public.haversine_km(-6.2000, 106.8166, pp.lat, pp.lng) between 0.45 and 3.05)
   from public.partner_presence pp join public.profiles p on p.id = pp.partner_id
   where p.is_demo),
  'mitra contoh berada 0,5–3 km dari posisi pemanggil');
-- Kembali ke Yogyakarta, 1,6 km (perkiraan lewat jalan) dari titik pesanan tes.
update public.partner_presence set lat = -7.7719, lng = 110.3700, updated_at = now();

select pg_temp.masuk('sari');
select pg_temp.harus_gagal(
  'select public.demo_place_near_me(0, 0)',
  'Hanya untuk akun demo', 'demo_place_near_me hanya untuk akun demo');

select pg_temp.keluar();
set local role anon;
select pg_temp.harus_gagal(
  $$select * from public.nearby_partners(-7.78, 110.37, 'motor')$$,
  'permission denied', 'pengguna yang belum login tidak bisa memanggil RPC');
reset role;


-- -----------------------------------------------------------------------------
-- 12. Admin
-- -----------------------------------------------------------------------------
select pg_temp.keluar();
select set_config('tes.total_order', (select count(*) from public.orders)::text, true);
select pg_temp.masuk('admin');
select pg_temp.cek(
  (select count(*) from public.orders) = current_setting('tes.total_order')::bigint,
  'admin bisa membaca semua order');
select pg_temp.cek(
  (select count(*) >= 8 from public.profiles),
  'admin bisa membaca semua profil');


-- -----------------------------------------------------------------------------
-- 13. Bayar digital: ditahan saat memesan, diteruskan ke mitra saat selesai
-- -----------------------------------------------------------------------------
-- Order Ban bocor (motor) dengan metode digital, estimasi Rp31.000. Status bayar
-- dan jumlah dana sengaja dikirim salah: database yang menentukan.
create function pg_temp.buat_digital(p_simpan text, p_estimasi integer default 31000)
returns void language plpgsql as $$
declare
  v_id uuid;
begin
  insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng,
                             distance_km, estimated_price, payment_method, payment_status, held_amount)
  values (auth.uid(), 'emergency', pg_temp.paket('Ban bocor (motor)'), -7.7830, 110.3700,
          1.6, p_estimasi, 'digital', 'paid', 9000000)
  returning id into v_id;
  perform pg_temp.simpan(p_simpan, v_id);
end;
$$;

-- Budi menerima order lalu menyelesaikannya dengan harga tertentu.
create function pg_temp.selesaikan(p_order text, p_harga integer)
returns public.orders language plpgsql as $$
declare
  v_order public.orders%rowtype;
begin
  perform pg_temp.masuk('budi');
  perform public.accept_order(pg_temp.id(p_order));
  perform public.update_order_status(pg_temp.id(p_order), 'on_the_way');
  perform public.update_order_status(pg_temp.id(p_order), 'in_progress');
  v_order := public.update_order_status(pg_temp.id(p_order), 'completed', p_harga, pg_temp.bukti(p_order));
  return v_order;
end;
$$;

select pg_temp.masuk('rina');
select pg_temp.buat_digital('digital1');
select pg_temp.cek(
  (select payment_method = 'digital' and payment_status = 'held' and held_amount = 31000
   from public.orders where id = pg_temp.id('digital1')),
  'digital: dana sebesar estimasi ditahan saat memesan');
select pg_temp.harus_gagal(
  format($$select public.pay_order(%L, 'cash')$$, pg_temp.id('digital1')),
  'tidak bisa dibayar', 'dana tidak bisa dicairkan sebelum order selesai');

select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('digital1'));
select pg_temp.cek(
  (select status = 'searching' and payment_status = 'held' and held_amount = 31000
   from public.cancel_order(pg_temp.id('digital1'), 'Motor saya mogok')),
  'mitra batal: dicarikan mitra lain, dana tetap ditahan');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select status = 'cancelled' and payment_status = 'refunded'
   from public.cancel_order(pg_temp.id('digital1'), 'Sudah ditolong teman')),
  'pelanggan batal: dana digital dikembalikan');

select pg_temp.buat_digital('digital2');
select pg_temp.cek(
  (select payment_status = 'paid' and partner_earning = 27900 from pg_temp.selesaikan('digital2', 31000)),
  'selesai sesuai estimasi: dana langsung diteruskan ke mitra');

select pg_temp.masuk('rina');
select pg_temp.buat_digital('digital3');
select pg_temp.cek(
  (select payment_status = 'paid' and final_price = 25000 and held_amount = 31000
   from pg_temp.selesaikan('digital3', 25000)),
  'selesai lebih murah: lunas, sisa dana tercatat untuk dikembalikan');

select pg_temp.masuk('rina');
select pg_temp.buat_digital('digital4');
select pg_temp.cek(
  (select payment_status = 'held' and final_price = 40000 from pg_temp.selesaikan('digital4', 40000)),
  'selesai lebih mahal: menunggu pelanggan membayar kekurangan');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select payment_status = 'paid' and payment_method = 'digital'
   from public.pay_order(pg_temp.id('digital4'), 'cash')),
  'kekurangan dibayar: lunas, metode tetap digital');

select pg_temp.buat_digital('digital5');
select pg_temp.keluar();
update public.orders set search_expires_at = now() - interval '1 second'
where id = pg_temp.id('digital5');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select cancel_reason = 'no_partner' and payment_status = 'refunded'
   from public.cancel_order(pg_temp.id('digital5'))),
  'tidak ada mitra: dana digital dikembalikan');

-- Order lama (sebelum bayar di awal) yang selesai tanpa metode bayar.
select pg_temp.keluar();
update public.orders set payment_method = null, payment_status = 'unpaid', held_amount = null
where id = pg_temp.id('digital2');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select payment_status = 'paid' and payment_method = 'cash'
   from public.pay_order(pg_temp.id('digital2'), 'cash')),
  'order lama yang belum dibayar tetap bisa dilunasi');


-- -----------------------------------------------------------------------------
-- Eskalasi ke derek: mitra menyarankan, pelanggan menjawab
-- -----------------------------------------------------------------------------
create function pg_temp.sarankan(p_order text) returns public.orders language sql as $$
  select public.request_towing(pg_temp.id(p_order), 'Mesin rusak berat', -7.76, 110.38, 'Bengkel Joko');
$$;

-- Order digital Rp31.000 (jarak 1,6 km -> biaya cek 25.000 + 3.000 x 2 = Rp31.000).
select pg_temp.buat_digital('naik1');
select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('naik1'));
select pg_temp.harus_gagal($$select pg_temp.sarankan('naik1')$$,
  'sedang dikerjakan', 'derek belum bisa disarankan sebelum kendaraan dikerjakan');
select public.update_order_status(pg_temp.id('naik1'), 'on_the_way');
select public.update_order_status(pg_temp.id('naik1'), 'in_progress');
select pg_temp.harus_gagal(
  format($$select public.request_towing(%L, '  ', -7.76, 110.38)$$, pg_temp.id('naik1')),
  'Pilih alasan', 'saran derek wajib punya alasan');
select pg_temp.harus_gagal(
  format($$select public.request_towing(%L, 'Kecelakaan', null, null)$$, pg_temp.id('naik1')),
  'Pilih tujuan', 'saran derek wajib punya tujuan');
select pg_temp.masuk('slamet');
select pg_temp.harus_gagal($$select pg_temp.sarankan('naik1')$$,
  'tidak ditemukan', 'mitra lain tidak bisa menyarankan derek');

select pg_temp.masuk('budi');
select pg_temp.cek(
  (select needs_towing and towing_answered_at is null and towing_address = 'Bengkel Joko'
   from pg_temp.sarankan('naik1')),
  'mitra menyarankan derek: menunggu jawaban pelanggan');
select pg_temp.harus_gagal($$select pg_temp.sarankan('naik1')$$,
  'sudah disarankan', 'saran derek tidak bisa dikirim dua kali');
select pg_temp.harus_gagal(
  format($$select public.respond_towing(%L, true)$$, pg_temp.id('naik1')),
  'Hanya pelanggan', 'mitra tidak bisa menyetujui sarannya sendiri');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 31000, pg_temp.bukti('naik1'))$$, pg_temp.id('naik1')),
  'Tunggu jawaban', 'order tidak bisa ditutup sebelum pelanggan menjawab');
select pg_temp.cek(
  (select not needs_towing and towing_answered_at is null
   from public.respond_towing(pg_temp.id('naik1'), false)),
  'mitra bisa menarik sarannya kembali');

select pg_temp.sarankan('naik1');
select pg_temp.masuk('sari');
select pg_temp.harus_gagal(
  format($$select public.respond_towing(%L, true)$$, pg_temp.id('naik1')),
  'tidak ditemukan', 'pelanggan lain tidak bisa menjawab');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select not needs_towing and towing_answered_at is not null
   from public.respond_towing(pg_temp.id('naik1'), false)),
  'pelanggan menolak: order dilanjutkan seperti biasa');
select pg_temp.harus_gagal(
  format($$select public.respond_towing(%L, true)$$, pg_temp.id('naik1')),
  'tidak berlaku', 'saran yang sudah dijawab tidak bisa dijawab lagi');

create function pg_temp.derek_dari(p_simpan text, p_asal text) returns void language plpgsql as $$
begin
  insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng,
                             dropoff_lat, dropoff_lng, distance_km, estimated_price,
                             escalated_from_order_id, needs_towing, towing_answered_at)
  values (auth.uid(), 'towing', pg_temp.paket('Derek motor'), -7.7830, 110.3700,
          -7.76, 110.38, 3.1, 196500, pg_temp.id(p_asal), true, now());
  perform pg_temp.simpan(p_simpan,
    (select id from public.orders where escalated_from_order_id = pg_temp.id(p_asal)));
end;
$$;
select pg_temp.harus_gagal($$select pg_temp.derek_dari('derek_naik', 'naik1')$$,
  'Order asal', 'derek eskalasi ditolak bila belum disetujui');

select pg_temp.masuk('budi');
select pg_temp.sarankan('naik1');
select pg_temp.masuk('rina');
select pg_temp.cek(
  (select needs_towing and towing_answered_at is not null
   from public.respond_towing(pg_temp.id('naik1'), true)),
  'pelanggan menyetujui derek');
select pg_temp.derek_dari('derek_naik', 'naik1');
select pg_temp.cek(
  (select status = 'searching' and not needs_towing and towing_answered_at is null
   from public.orders where id = pg_temp.id('derek_naik')),
  'derek eskalasi dibuat selagi montir belum menutup ordernya');

select pg_temp.masuk('sari');
select pg_temp.harus_gagal($$select pg_temp.derek_dari('derek_sari', 'naik1')$$,
  'Order asal', 'pelanggan lain tidak bisa memakai order ini sebagai asal derek');

select pg_temp.masuk('budi');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 90000)$$, pg_temp.id('naik1')),
  'Foto bukti', 'foto kondisi kendaraan tetap wajib');
select pg_temp.cek(
  (select final_price = 31000 and partner_earning = 27900 and payment_status = 'paid'
   from public.update_order_status(pg_temp.id('naik1'), 'completed', 90000, pg_temp.bukti('naik1'))),
  'order yang dieskalasi ditagih biaya cek, bukan harga isian mitra');

-- -----------------------------------------------------------------------------
-- Chat per order
-- -----------------------------------------------------------------------------
create function pg_temp.kirim(p_order text, p_isi text, p_foto text default null)
returns public.messages language sql as $$
  select public.send_message(gen_random_uuid(), pg_temp.id(p_order), p_isi, p_foto);
$$;

select pg_temp.masuk('rina');
select public.cancel_order(pg_temp.id('derek_naik'), 'Batal diderek');
select pg_temp.buat_digital('chat1');
select pg_temp.harus_gagal($$select pg_temp.kirim('chat1', 'Halo')$$,
  'selama pesanan ditangani', 'chat belum bisa dipakai selagi mencari montir');
select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('chat1'));

select pg_temp.masuk('rina');
select pg_temp.cek(
  (select body = 'Saya di depan minimarket' and sender_id = pg_temp.u('rina')
          and partner_id = pg_temp.u('budi') and read_at is null
   from pg_temp.kirim('chat1', '  Saya di depan minimarket ')),
  'pelanggan mengirim pesan ke montirnya');
select pg_temp.harus_gagal($$select pg_temp.kirim('chat1', '   ')$$,
  'Tulis pesan', 'pesan kosong ditolak');
select pg_temp.harus_gagal($$select pg_temp.kirim('chat1', repeat('a', 501))$$,
  'maksimal 500', 'pesan terlalu panjang ditolak');
select pg_temp.harus_gagal($$select pg_temp.kirim('chat1', null, 'order-lain/chat-1.jpg')$$,
  'Foto tidak valid', 'foto di luar folder order ditolak');
select pg_temp.cek(
  (select photo_path is not null and body is null
   from pg_temp.kirim('chat1', null, pg_temp.id('chat1') || '/chat-1.jpg')),
  'foto boleh dikirim tanpa teks');
select pg_temp.harus_gagal(
  format($$insert into public.messages (order_id, partner_id, sender_id, body)
           values (%L, %L, %L, 'palsu')$$, pg_temp.id('chat1'), pg_temp.u('budi'), pg_temp.u('budi')),
  'permission denied', 'pesan tidak bisa ditulis langsung ke tabel');
select pg_temp.harus_gagal($$update public.messages set body = 'diubah'$$,
  'permission denied', 'pesan terkirim tidak bisa diubah');

-- Kirim ulang dengan id yang sama tidak menggandakan pesan.
select public.send_message('00000000-0000-4000-b000-0000000000c1', pg_temp.id('chat1'), 'Halo');
select public.send_message('00000000-0000-4000-b000-0000000000c1', pg_temp.id('chat1'), 'Halo');
select pg_temp.cek(
  (select count(*) = 1 from public.messages where id = '00000000-0000-4000-b000-0000000000c1'),
  'kirim ulang pesan yang sama tidak membuat pesan ganda');

select pg_temp.masuk('sari');
select pg_temp.cek((select count(*) = 0 from public.messages),
  'pelanggan lain tidak bisa membaca chat');
select pg_temp.harus_gagal($$select pg_temp.kirim('chat1', 'Halo')$$,
  'tidak ditemukan', 'pelanggan lain tidak bisa mengirim chat');
select pg_temp.cek(public.mark_messages_read(pg_temp.id('chat1')) = 0,
  'orang lain tidak bisa menandai chat dibaca');

select pg_temp.masuk('budi');
select pg_temp.cek(
  (select count(*) = 3 from public.messages where order_id = pg_temp.id('chat1')),
  'montir membaca chat order-nya');
select pg_temp.kirim('chat1', 'Siap, saya berangkat');
select pg_temp.cek(public.mark_messages_read(pg_temp.id('chat1')) = 3,
  'menandai dibaca hanya berlaku untuk pesan lawan bicara');
select pg_temp.cek(
  (select count(*) = 1 from public.messages
   where order_id = pg_temp.id('chat1') and read_at is null and sender_id = pg_temp.u('budi')),
  'pesan sendiri tetap belum dibaca sampai pelanggan membukanya');

-- Montir membatalkan, montir lain mengambil: percakapan lama tetap tertutup.
select public.cancel_order(pg_temp.id('chat1'), 'Ban motor saya bocor');
select pg_temp.cek(
  (select count(*) = 0 from public.messages where order_id = pg_temp.id('chat1')),
  'montir yang sudah melepas order tidak lagi membaca chat-nya');
select pg_temp.masuk('joko');
select public.accept_order(pg_temp.id('chat1'));
select pg_temp.cek(
  (select count(*) = 0 from public.messages where order_id = pg_temp.id('chat1')),
  'montir pengganti tidak bisa membaca chat montir sebelumnya');
select pg_temp.cek(public.mark_messages_read(pg_temp.id('chat1')) = 0,
  'montir pengganti tidak menandai chat montir sebelumnya');
select pg_temp.kirim('chat1', 'Halo, ini Bengkel Joko');

select pg_temp.masuk('rina');
select pg_temp.cek(
  (select count(*) = 5 from public.messages where order_id = pg_temp.id('chat1')),
  'pelanggan membaca semua chat pada pesanannya');
select public.cancel_order(pg_temp.id('chat1'), 'Sudah beres sendiri');
select pg_temp.harus_gagal($$select pg_temp.kirim('chat1', 'Halo')$$,
  'selama pesanan ditangani', 'chat ditutup setelah pesanan berakhir');

-- -----------------------------------------------------------------------------
-- 14. Pendaftaran mitra, kuis, dan verifikasi admin
-- -----------------------------------------------------------------------------
-- Akun khusus tes supaya tidak bergantung pada keadaan akun demo.
select pg_temp.keluar();
create function pg_temp.akun_baru(p_id uuid, p_nama text, p_tipe text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
          'tes.' || left(p_id::text, 8) || p_tipe || '@montirgo.test',
          jsonb_build_object('full_name', p_nama, 'role', 'partner', 'partner_type', p_tipe), now(), now());
$$;
select pg_temp.akun_baru('00000000-0000-4000-a000-0000000000a1', 'Tes Montir', 'montir');
select pg_temp.akun_baru('00000000-0000-4000-a000-0000000000a2', 'Tes Derek', 'towing');
select pg_temp.akun_baru('00000000-0000-4000-a000-0000000000a3', 'Tes Pemilik', 'bengkel');

create function pg_temp.masuk_id(p_id uuid) returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', p_id::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end;
$$;
create function pg_temp.a(p_nomor integer) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-a000-0000000000a' || p_nomor)::uuid;
$$;
-- Meniru unggah foto ke Storage lalu mencatatnya.
create function pg_temp.unggah(p_id uuid, p_jenis text, p_slot integer) returns text language plpgsql as $$
declare v_path text := p_id || '/' || p_jenis || '-' || gen_random_uuid() || '.jpg';
begin
  perform pg_temp.keluar();
  insert into storage.objects (bucket_id, name) values ('partner-docs', v_path);
  perform pg_temp.masuk_id(p_id);
  perform public.save_document(p_jenis, p_slot, v_path);
  return v_path;
end;
$$;
create function pg_temp.unggah_semua(p_id uuid, p_tipe public.partner_type) returns void language plpgsql as $$
declare d record;
begin
  perform pg_temp.keluar();
  for d in select * from public.required_documents(p_tipe) loop
    perform pg_temp.unggah(p_id, d.doc_type, d.slot);
  end loop;
end;
$$;
-- Jawaban dengan p_benar soal pertama benar dan sisanya salah.
create function pg_temp.jawaban(p_id uuid, p_benar integer) returns integer[] language plpgsql as $$
declare v integer[];
begin
  perform pg_temp.keluar();
  select array_agg(case when u.n <= p_benar then k.ke else (k.ke + 1) % 4 end order by u.n) into v
  from public.quiz_attempts t, unnest(t.question_ids) with ordinality u (id, n)
  join public.quiz_questions q on q.id = u.id
  cross join lateral (select i.ke - 1 as ke
                      from unnest(array(select t2.option_order[x] from public.quiz_attempts t2,
                                          generate_series((u.n - 1) * 4 + 1, u.n * 4) x
                                        where t2.id = (select id from public.quiz_attempts
                                                       where user_id = p_id and finished_at is null)
                                        order by x)) with ordinality i (asli, ke)
                      where i.asli = q.correct_index) k
  where t.user_id = p_id and t.finished_at is null;
  perform pg_temp.masuk_id(p_id);
  return v;
end;
$$;
create function pg_temp.kerjakan(p_id uuid, p_benar integer) returns integer language plpgsql as $$
declare v_id uuid; v_jawab integer[];
begin
  perform pg_temp.masuk_id(p_id);
  v_id := (public.start_quiz() ->> 'attempt_id')::uuid;
  v_jawab := pg_temp.jawaban(p_id, p_benar);
  return (public.submit_quiz(v_id, v_jawab)).score;
end;
$$;

select pg_temp.cek((select count(*) = 40 from public.quiz_questions), 'bank soal berisi 40 soal');
select pg_temp.cek((select bool_and((select count(*) from public.quiz_questions
    where category = k and scope in ('umum', l)) >= 5)
  from unnest(array['mesin', 'kelistrikan', 'keselamatan']) k, unnest(array['motor', 'mobil', 'derek']) l),
  'setiap spesialisasi punya cukup soal di setiap kategori');

-- Montir: hak akses langsung ke tabel ditolak.
select pg_temp.masuk_id(pg_temp.a(1));
select pg_temp.cek((select count(*) = 0 from public.quiz_questions), 'mitra tidak bisa membaca bank soal');
select pg_temp.harus_gagal($$insert into public.partner_applications (user_id, quiz_passed) values (auth.uid(), true)$$,
  'permission denied', 'pengajuan tidak bisa ditulis langsung');
select pg_temp.harus_gagal($$insert into public.quiz_attempts (user_id, question_ids, option_order, passed) values (auth.uid(), '{}', '{}', true)$$,
  'permission denied', 'hasil kuis tidak bisa ditulis langsung');
select pg_temp.harus_gagal($$select public.quiz_payload(null)$$, 'permission denied', 'fungsi bantu kuis tidak bisa dipanggil');
select pg_temp.harus_gagal($$select public.start_quiz()$$, 'bukti keahlian dulu', 'kuis menunggu spesialisasi diisi');
select pg_temp.harus_gagal($$select public.save_application(p_nik_last4 => '3401123456780001')$$,
  '4 digit terakhir', 'NIK utuh ditolak');
select pg_temp.harus_gagal($$select public.submit_application()$$, 'dokumen identitas', 'pengajuan kosong tidak bisa dikirim');

select public.save_application(p_nik_last4 => '0001', p_consent_version => 'v1.0');
select public.save_application(p_specialization => '{motor}', p_experience_years => 3, p_reference_name => ' Bengkel A ');
select pg_temp.cek((select nik_last4 = '0001' and consent_at is not null and reference_name = 'Bengkel A'
    and photo_code ~ '^MG-[A-F2-9]{4}$' from public.partner_applications where user_id = auth.uid()),
  'isian tersimpan bertahap dan kode foto dibuat server');
select public.save_application(p_reference_name => '');
select pg_temp.cek((select reference_name is null and nik_last4 = '0001' from public.partner_applications where user_id = auth.uid()),
  'teks kosong menghapus isian opsional tanpa mengubah yang lain');

select pg_temp.harus_gagal(format($$select public.save_document('ktp', 1, '%s/ktp-tidak-ada.jpg')$$, auth.uid()),
  'belum terunggah', 'foto yang tidak ada di Storage ditolak');
select pg_temp.harus_gagal(format($$select public.save_document('ktp', 1, '%s/ktp-x.jpg')$$, pg_temp.u('budi')),
  'belum terunggah', 'foto di folder orang lain ditolak');
select pg_temp.unggah(pg_temp.a(1), 'ktp', 1);
select pg_temp.harus_gagal($$select public.submit_application()$$, 'foto wajib', 'foto wajib harus lengkap');
select pg_temp.unggah_semua(pg_temp.a(1), 'montir');
select pg_temp.cek((select count(*) = 8 from public.partner_documents), 'foto pengganti tidak menggandakan dokumen');
select pg_temp.harus_gagal($$select public.submit_application()$$, 'kuis dulu', 'kuis wajib lulus sebelum dikirim');

-- Kuis.
select pg_temp.cek((select jsonb_array_length(k -> 'questions') = 15
    and (k -> 'questions' -> 0 -> 'options') is not null and k::text not like '%correct%'
    and jsonb_array_length(k -> 'questions' -> 14 -> 'options') = 4
    and (k ->> 'seconds_left')::integer between 1190 and 1200
  from (select public.start_quiz() as k) s), 'kuis berisi 15 soal tanpa kunci jawaban');
select pg_temp.cek((select public.start_quiz() ->> 'attempt_id' = id::text from public.quiz_attempts),
  'kuis yang berjalan dilanjutkan, bukan percobaan baru');
select pg_temp.cek(pg_temp.kerjakan(pg_temp.a(1), 10) = 10, 'skor 10 dihitung di server');
select pg_temp.cek((select not passed and (category_scores ->> 'mesin')::integer
    + (category_scores ->> 'kelistrikan')::integer + (category_scores ->> 'keselamatan')::integer = 10
  from public.quiz_attempts), '10 benar belum lulus dan skor per kategori cocok');
select pg_temp.cek((select (public.submit_quiz(id, array_fill(0, array[15]))).score = 10 from public.quiz_attempts),
  'mengirim ulang tidak mengubah hasil kuis');
select pg_temp.harus_gagal($$select public.start_quiz()$$, '24 jam', 'kuis diulang setelah 24 jam');
select pg_temp.keluar();
update public.quiz_attempts set started_at = now() - interval '26 hours', finished_at = now() - interval '25 hours'
where user_id = pg_temp.a(1);
-- Terlambat: jawaban benar pun tidak dinilai.
select pg_temp.masuk_id(pg_temp.a(1));
select public.start_quiz();
select pg_temp.simpan('kuis', id) from public.quiz_attempts where finished_at is null;
select set_config('tes.jawab', pg_temp.jawaban(pg_temp.a(1), 15)::text, true);
select pg_temp.keluar();
update public.quiz_attempts set started_at = now() - interval '22 minutes' where id = pg_temp.id('kuis');
select pg_temp.masuk_id(pg_temp.a(1));
select pg_temp.cek((public.submit_quiz(pg_temp.id('kuis'), current_setting('tes.jawab')::integer[])).score = 0,
  'jawaban setelah waktu habis tidak dinilai');
select pg_temp.keluar();
update public.quiz_attempts set started_at = now() - interval '25 hours', finished_at = now() - interval '25 hours'
where id = pg_temp.id('kuis');
select pg_temp.cek(pg_temp.kerjakan(pg_temp.a(1), 11) = 11, 'percobaan ketiga masih boleh');
select pg_temp.cek((select quiz_passed from public.partner_applications where user_id = auth.uid()), '11 benar lulus');
select pg_temp.harus_gagal($$select public.start_quiz()$$, 'sudah lulus', 'kuis tidak diulang setelah lulus');

-- Kirim, lalu terkunci.
select public.submit_application();
select pg_temp.cek((select verification_status = 'pending_verification' from public.profiles where id = auth.uid()),
  'pengajuan lengkap menunggu verifikasi');
select pg_temp.cek(not public.can_edit_application(), 'foto tidak bisa diubah selama diperiksa');
select pg_temp.harus_gagal($$select public.save_application(p_nik_last4 => '9999')$$, 'tidak bisa diubah', 'isian terkunci selama diperiksa');
select pg_temp.harus_gagal(format($$select public.review_application(%L, 'verified')$$, auth.uid()),
  'Hanya admin', 'mitra tidak bisa menyetujui dirinya sendiri');

-- Orang lain tidak melihat berkasnya.
select pg_temp.masuk('budi');
select pg_temp.cek((select count(*) = 0 from public.partner_applications)
    and (select count(*) = 0 from public.partner_documents) and (select count(*) = 0 from public.quiz_attempts),
  'mitra lain tidak bisa membaca pengajuan');
select pg_temp.harus_gagal($$select public.demo_reset_application()$$, 'akun demo pendaftaran',
  'akun Demo Mitra tidak bisa direset lewat alat demo');

-- Admin meminta revisi.
select pg_temp.masuk('admin');
select pg_temp.cek((select count(*) = 8 from public.partner_documents d
    join public.partner_applications a on a.id = d.application_id where a.user_id = pg_temp.a(1)),
  'admin membaca dokumen pengajuan');
select pg_temp.harus_gagal(format($$select public.review_application(%L, 'needs_revision')$$, pg_temp.a(1)),
  'Tulis catatan', 'revisi wajib disertai catatan');
select pg_temp.harus_gagal(format($$select public.review_application(%L, 'suspended', 'x')$$, pg_temp.a(1)),
  'tidak dikenal', 'keputusan lain ditolak');
select public.review_application(pg_temp.a(1), 'needs_revision', 'Foto SIM buram',
  array(select d.id from public.partner_documents d join public.partner_applications a on a.id = d.application_id
        where a.user_id = pg_temp.a(1) and d.doc_type = 'sim'));
select pg_temp.masuk_id(pg_temp.a(1));
select pg_temp.cek((select count(*) filter (where is_verified = false) = 1 and count(*) filter (where is_verified) = 7
    from public.partner_documents), 'hanya foto yang ditandai perlu diunggah ulang');
select pg_temp.harus_gagal($$select public.submit_application()$$, 'Unggah ulang', 'revisi belum dikerjakan tidak bisa dikirim');
select pg_temp.unggah(pg_temp.a(1), 'sim', 1);
select public.submit_application();

-- Admin menyetujui.
select pg_temp.masuk('admin');
select public.review_application(pg_temp.a(1), 'verified');
select pg_temp.cek((select verification_status = 'verified' and is_probation and vehicle_types = '{motor}'
    from public.profiles where id = pg_temp.a(1)), 'mitra disetujui dengan masa percobaan');
select pg_temp.cek((select count(*) > 0 and bool_and(c.is_light and c.vehicle_type = 'motor' and c.service_type <> 'towing')
    from public.partner_services s join public.service_catalog c on c.id = s.catalog_id where s.partner_id = pg_temp.a(1)),
  'mitra baru langsung punya layanan ringan sesuai spesialisasinya');
select pg_temp.harus_gagal(format($$select public.review_application(%L, 'rejected', 'x')$$, pg_temp.a(1)),
  'tidak menunggu', 'pengajuan yang sudah diputuskan tidak bisa diputuskan lagi');
select pg_temp.masuk_id(pg_temp.a(1));
delete from public.partner_documents;
select pg_temp.cek((select count(*) = 8 from public.partner_documents), 'mitra tidak bisa menghapus catatan dokumen');

-- Derek: dari pendaftaran sampai menerima order selama masa percobaan.
select pg_temp.masuk_id(pg_temp.a(2));
select public.save_application(p_nik_last4 => '0002', p_consent_version => 'v1.0', p_experience_years => 6,
  p_tow_type => 'flatbed', p_tow_capacity_kg => 3000);
select pg_temp.unggah_semua(pg_temp.a(2), 'towing');
select pg_temp.cek(pg_temp.kerjakan(pg_temp.a(2), 15) = 15, 'kuis derek bisa dikerjakan tanpa spesialisasi');
select pg_temp.keluar();
select pg_temp.cek((select bool_and(q.scope in ('umum', 'derek')) from public.quiz_attempts t
    cross join lateral unnest(t.question_ids) i join public.quiz_questions q on q.id = i where t.user_id = pg_temp.a(2)),
  'soal derek hanya soal umum dan derek');
select pg_temp.masuk_id(pg_temp.a(2));
select public.submit_application();
select pg_temp.masuk('admin');
select public.review_application(pg_temp.a(2), 'verified', null, null);
select pg_temp.masuk('rina');
insert into public.orders (customer_id, service_type, package_id, pickup_lat, pickup_lng, dropoff_lat, dropoff_lng, estimated_price)
select auth.uid(), 'towing', pg_temp.paket('Derek motor'), -7.78, 110.37, -7.80, 110.38, 180000
returning pg_temp.simpan('derek_baru', id);
select pg_temp.masuk_id(pg_temp.a(2));
update public.profiles set is_online = true where id = auth.uid();
insert into public.partner_presence (partner_id, lat, lng) values (auth.uid(), -7.78, 110.38);
select pg_temp.cek((public.accept_order(pg_temp.id('derek_baru'))).partner_id = pg_temp.a(2),
  'mitra derek masa percobaan bisa menerima order derek');

-- Bengkel: ditolak, lalu mengulang setelah 7 hari.
select pg_temp.masuk_id(pg_temp.a(3));
select public.save_application(p_nik_last4 => '0003', p_consent_version => 'v1.0', p_experience_years => 10,
  p_specialization => '{motor,mobil}');
select pg_temp.unggah_semua(pg_temp.a(3), 'bengkel');
select pg_temp.kerjakan(pg_temp.a(3), 12);
select pg_temp.harus_gagal($$select public.submit_application()$$, 'data bukti keahlian', 'data bengkel wajib lengkap');
select public.save_application(p_business_name => 'Bengkel Tes', p_business_address => 'Jl. Tes 1',
  p_business_lat => -7.78, p_business_lng => 110.37, p_mechanic_name => 'Tono');
select public.submit_application();
select pg_temp.masuk('admin');
select public.review_application(pg_temp.a(3), 'rejected', 'Foto bukan bengkel sendiri');
delete from public.partner_documents d using public.partner_applications a
where a.id = d.application_id and a.user_id = pg_temp.a(3);
select pg_temp.cek((select count(*) = 0 from public.partner_documents d
    join public.partner_applications a on a.id = d.application_id where a.user_id = pg_temp.a(3)),
  'admin bisa menghapus dokumen pengajuan yang ditolak');
select pg_temp.masuk_id(pg_temp.a(3));
select pg_temp.harus_gagal($$select public.restart_application()$$, '7 hari', 'pengajuan ditolak belum bisa diulang');
select pg_temp.keluar();
update public.partner_applications set reviewed_at = now() - interval '8 days' where user_id = pg_temp.a(3);
select pg_temp.masuk_id(pg_temp.a(3));
select public.restart_application();
select pg_temp.unggah_semua(pg_temp.a(3), 'bengkel');
select public.submit_application();
select pg_temp.masuk('admin');
select public.review_application(pg_temp.a(3), 'verified');
select pg_temp.cek((select full_name = 'Bengkel Tes' from public.profiles where id = pg_temp.a(3)),
  'bengkel tampil dengan nama bengkelnya setelah disetujui');

-- Alat demo.
select pg_temp.keluar();
update public.profiles set is_demo = true where id = pg_temp.a(1);
select pg_temp.masuk_id(pg_temp.a(1));
select public.demo_reset_application();
select pg_temp.cek((select verification_status = 'draft' and not is_probation from public.profiles where id = auth.uid())
    and (select count(*) = 0 from public.partner_applications), 'akun demo bisa mengulang pendaftaran');

-- -----------------------------------------------------------------------------
-- 15. Servis di Dealer Resmi (simulasi)
-- -----------------------------------------------------------------------------
select pg_temp.keluar();
create function pg_temp.d(p_no integer) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-c000-00000000000' || p_no)::uuid $$;
create function pg_temp.v(p_no integer) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-b000-00000000000' || p_no)::uuid $$;
-- Jam WIB, p_hari dari hari ini.
create function pg_temp.jam(p_hari integer, p_jam integer) returns timestamptz language sql stable as $$
  select ((now() at time zone 'Asia/Jakarta')::date + p_hari + make_interval(hours => p_jam)) at time zone 'Asia/Jakarta' $$;
create function pg_temp.tgl(p_hari integer) returns date language sql stable as $$
  select (now() at time zone 'Asia/Jakarta')::date + p_hari $$;
create function pg_temp.booking(p_dealer integer, p_kendaraan uuid, p_jadwal timestamptz,
                                p_gratis boolean default false, p_mode text default 'at_dealer')
returns public.dealer_bookings language sql as $$
  select public.create_dealer_booking(pg_temp.d(p_dealer), p_kendaraan, p_mode::public.dealer_service_mode,
                                      p_gratis, p_jadwal, '  rem bunyi ',
                                      case when p_mode = 'home_visit' then -7.78 end,
                                      case when p_mode = 'home_visit' then 110.37 end, 'Jl. Tes 1') $$;

-- Data awal yang pasti: booking dan jatah gratis akun demo bisa sudah berubah saat latihan.
update public.dealer_bookings set status = 'cancelled', cancel_reason = 'tes'
where status in ('confirmed', 'vehicle_received', 'in_progress');
insert into public.vehicles (id, user_id, type, brand, model, plate_number, free_service_total, free_service_used, free_service_max_km)
values ('00000000-0000-4000-b000-000000000091', pg_temp.u('rina'), 'motor', ' honda', 'Vario', 'AB 91 T', 4, 1, 4000),
       ('00000000-0000-4000-b000-000000000092', pg_temp.u('sari'), 'motor', 'Honda', 'Scoopy', 'AB 92 T', null, 0, null),
       ('00000000-0000-4000-b000-000000000093', pg_temp.u('rina'), 'motor', 'Vespa', 'Sprint', 'AB 93 T', null, 0, null);

select pg_temp.masuk('rina');
select pg_temp.cek((select count(*) = 3 and bool_and(lower(brand) = 'honda' and vehicle_type = 'motor')
    from public.nearby_dealers('00000000-0000-4000-b000-000000000091', -7.78, 110.37)),
  'dealer disaring menurut merek dan jenis kendaraan');
select pg_temp.cek((select bool_and(next_slot >= now() + interval '1 hour')
    from public.nearby_dealers('00000000-0000-4000-b000-000000000091', -7.78, 110.37)),
  'setiap dealer punya slot kosong terdekat');
select pg_temp.cek((select count(*) = 0 from public.nearby_dealers('00000000-0000-4000-b000-000000000093', -7.78, 110.37)),
  'merek tanpa dealer menghasilkan daftar kosong');
select pg_temp.cek((select count(*) = 0 from public.nearby_dealers('00000000-0000-4000-b000-000000000092', -7.78, 110.37)),
  'kendaraan orang lain tidak bisa dipakai mencari dealer');
select pg_temp.cek((select count(*) = 8 and min(starts_at) = pg_temp.jam(1, 8) and max(starts_at) = pg_temp.jam(1, 15)
    and not bool_or(is_full) from public.dealer_slots(pg_temp.d(2), pg_temp.tgl(1))),
  'slot besok pukul 08.00 sampai 15.00 WIB, semua kosong');

select pg_temp.harus_gagal($$select pg_temp.booking(5, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9))$$,
  'tidak melayani merek', 'dealer merek lain ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000092', pg_temp.jam(1, 9))$$,
  'tidak ditemukan', 'booking dengan kendaraan orang lain ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 16))$$,
  'tidak melayani jam', 'jam di luar jam buka ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9) + interval '30 minutes')$$,
  'tidak melayani jam', 'jam setengah ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000091', pg_temp.jam(-1, 9))$$,
  'terlalu dekat', 'jadwal lampau ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000091', pg_temp.jam(20, 9))$$,
  '14 hari', 'jadwal terlalu jauh ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), false, 'home_visit')$$,
  'servis ke rumah', 'servis ke rumah ditolak bila dealer tidak melayani');
select pg_temp.harus_gagal($$select public.create_dealer_booking(pg_temp.d(1), '00000000-0000-4000-b000-000000000091',
    'home_visit', false, pg_temp.jam(1, 9))$$, 'lokasi', 'servis ke rumah wajib punya lokasi');

-- Booking gratis di dealer berkapasitas satu.
select pg_temp.simpan('dealer1', (pg_temp.booking(2, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), true)).id);
select pg_temp.cek((select status = 'confirmed' and booking_code ~ '^DLR-[0-9]{4}-[0-9]{4}$' and service_fee = 0
      and free_service_number = 2 and home_service_fee = 0 and est_parts_price = 45000 and notes = 'rem bunyi'
      and visit_lat is null and visit_address is null
    from public.dealer_bookings where id = pg_temp.id('dealer1')),
  'booking gratis langsung dikonfirmasi dengan jasa Rp0 dan jatah ke-2');
select pg_temp.cek((select is_full from public.dealer_slots(pg_temp.d(2), pg_temp.tgl(1)) where starts_at = pg_temp.jam(1, 9)),
  'slot menjadi penuh setelah kapasitas habis');
select pg_temp.harus_gagal($$select pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(2, 9), true)$$,
  'masih punya booking', 'satu kendaraan hanya satu booking berjalan');
select pg_temp.harus_gagal($$update public.dealer_bookings set status = 'completed'$$,
  'permission denied', 'booking tidak bisa diubah langsung dari aplikasi');
select pg_temp.harus_gagal($$insert into public.dealer_bookings (booking_code, customer_id, dealer_id, mode, scheduled_at, service_fee)
    values ('X', auth.uid(), pg_temp.d(1), 'at_dealer', now(), 0)$$,
  'permission denied', 'booking tidak bisa dibuat langsung dari aplikasi');
select pg_temp.harus_gagal($$insert into public.dealers (name, brand, vehicle_type, address, lat, lng, regular_price)
    values ('X', 'Honda', 'motor', 'x', 0, 0, 0)$$, 'row-level security', 'pelanggan tidak bisa menambah dealer');

select pg_temp.masuk('sari');
select pg_temp.cek((select count(*) = 0 from public.dealer_bookings where id = pg_temp.id('dealer1')),
  'booking orang lain tidak terlihat');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000092', pg_temp.jam(1, 9))$$,
  'penuh', 'jam yang penuh ditolak');
select pg_temp.harus_gagal($$select pg_temp.booking(2, '00000000-0000-4000-b000-000000000092', pg_temp.jam(1, 10), true)$$,
  'sudah habis', 'kendaraan tanpa jatah tidak bisa memakai paket gratis');
select pg_temp.harus_gagal($$select public.cancel_dealer_booking(pg_temp.id('dealer1'), 'iseng')$$,
  'tidak ditemukan', 'booking orang lain tidak bisa dibatalkan');
select pg_temp.harus_gagal($$select public.advance_dealer_booking(pg_temp.id('dealer1'))$$,
  'tidak ditemukan', 'status booking orang lain tidak bisa dimajukan');
select pg_temp.harus_gagal($$select public.claim_dealer_slot(pg_temp.d(2), now())$$,
  'permission denied', 'fungsi bantu dealer tidak bisa dipanggil dari aplikasi');
select pg_temp.simpan('dealer2', (pg_temp.booking(1, '00000000-0000-4000-b000-000000000092', pg_temp.jam(1, 9), false, 'home_visit')).id);
select pg_temp.cek((select service_fee = 75000 and home_service_fee = 25000 and visit_lat = -7.78 and visit_address = 'Jl. Tes 1'
      and free_service_number is null from public.dealer_bookings where id = pg_temp.id('dealer2')),
  'servis ke rumah reguler memuat biaya jasa, kunjungan, dan alamat');

-- Ubah jadwal, lalu jalankan sampai selesai.
select pg_temp.masuk('rina');
select pg_temp.harus_gagal($$select public.reschedule_dealer_booking(pg_temp.id('dealer1'), pg_temp.jam(1, 7))$$,
  'tidak melayani jam', 'ubah jadwal ke jam tutup ditolak');
select pg_temp.cek((public.reschedule_dealer_booking(pg_temp.id('dealer1'), pg_temp.jam(2, 15))).scheduled_at = pg_temp.jam(2, 15),
  'jadwal booking bisa diubah');
select pg_temp.cek((select not is_full from public.dealer_slots(pg_temp.d(2), pg_temp.tgl(1)) where starts_at = pg_temp.jam(1, 9)),
  'slot lama kosong lagi setelah jadwal diubah');
select pg_temp.cek((public.advance_dealer_booking(pg_temp.id('dealer1'))).status = 'vehicle_received', 'simulasi: kendaraan diterima');
select pg_temp.harus_gagal($$select public.reschedule_dealer_booking(pg_temp.id('dealer1'), pg_temp.jam(3, 9))$$,
  'tidak bisa diubah', 'jadwal terkunci setelah kendaraan diterima');
select pg_temp.harus_gagal($$select public.cancel_dealer_booking(pg_temp.id('dealer1'), 'Jadwal berubah')$$,
  'tidak bisa dibatalkan', 'booking terkunci setelah kendaraan diterima');
select pg_temp.cek((public.advance_dealer_booking(pg_temp.id('dealer1'))).status = 'in_progress', 'simulasi: dikerjakan');
select pg_temp.harus_gagal($$select public.advance_dealer_booking(pg_temp.id('dealer1'))$$,
  'odometer', 'selesai wajib mencatat odometer');
select pg_temp.cek((public.advance_dealer_booking(pg_temp.id('dealer1'), 3900)).odometer_km = 3900, 'simulasi: selesai dengan odometer');
select pg_temp.cek((select free_service_used = 2 from public.vehicles where id = '00000000-0000-4000-b000-000000000091'),
  'jatah servis gratis terpakai satu setelah selesai');
select pg_temp.harus_gagal($$select public.advance_dealer_booking(pg_temp.id('dealer1'))$$,
  'sudah selesai', 'booking selesai tidak bisa dimajukan lagi');

-- Batal tidak memakai jatah, dan kendaraannya bisa dibooking lagi.
select pg_temp.simpan('dealer3', (pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), true)).id);
select pg_temp.harus_gagal($$select public.cancel_dealer_booking(pg_temp.id('dealer3'), ' ')$$, 'alasan', 'batal wajib beralasan');
select pg_temp.cek((public.cancel_dealer_booking(pg_temp.id('dealer3'), 'Jadwal saya berubah')).status = 'cancelled', 'booking bisa dibatalkan');
select pg_temp.cek((select free_service_used = 2 from public.vehicles where id = '00000000-0000-4000-b000-000000000091'),
  'booking batal tidak memakai jatah gratis');
select pg_temp.cek((pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), true)).free_service_number = 3,
  'setelah batal, kendaraan bisa dibooking lagi dengan jatah berikutnya');

-- Batas km jatah gratis: odometer terakhir Vario 3.900 km dari booking dealer1.
select public.cancel_dealer_booking(id, 'tes') from public.dealer_bookings
where vehicle_id = '00000000-0000-4000-b000-000000000091' and status = 'confirmed';
update public.vehicles set free_service_max_km = 3899 where id = '00000000-0000-4000-b000-000000000091';
select pg_temp.harus_gagal($$select pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), true)$$,
  'sampai 3.899 km, sedangkan odometer terakhir 3.900 km', 'jatah gratis ditolak bila odometer melewati batas km');
select pg_temp.simpan('dealer4', (pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9))).id);
select pg_temp.cek((select service_fee = 75000 from public.dealer_bookings where id = pg_temp.id('dealer4')),
  'paket reguler tetap bisa dipesan setelah lewat batas km');
select public.cancel_dealer_booking(pg_temp.id('dealer4'), 'tes');
update public.vehicles set free_service_max_km = 3900 where id = '00000000-0000-4000-b000-000000000091';
select pg_temp.cek((pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), true)).free_service_number = 3,
  'jatah gratis masih berlaku tepat di batas km');
select public.cancel_dealer_booking(id, 'tes') from public.dealer_bookings
where vehicle_id = '00000000-0000-4000-b000-000000000091' and status = 'confirmed';
update public.vehicles set free_service_max_km = null where id = '00000000-0000-4000-b000-000000000091';
select pg_temp.cek((pg_temp.booking(1, '00000000-0000-4000-b000-000000000091', pg_temp.jam(1, 9), true)).free_service_number = 3,
  'jatah gratis tanpa batas km selalu berlaku');
select pg_temp.harus_gagal($$select public.last_odometer('00000000-0000-4000-b000-000000000091')$$,
  'permission denied', 'odometer kendaraan lain tidak bisa diintip lewat fungsi bantu');

select public.demo_place_near_me(1.0, 100.0);
select pg_temp.cek((select bool_and(public.haversine_km(1.0, 100.0, lat, lng) between 0.4 and 3.1) from public.dealers),
  'alat demo ikut memindahkan dealer ke dekat pengguna');

select pg_temp.masuk('admin');
select pg_temp.cek((select count(*) = 3 from public.dealer_bookings where id in (pg_temp.id('dealer1'), pg_temp.id('dealer2'), pg_temp.id('dealer3'))),
  'admin melihat semua booking dealer');

-- 16. Pengingat servis --------------------------------------------------------------
-- Vario (91) milik Rina: servis dealer di 3.900 km (dealer1) mengisi semua paket.
create function pg_temp.km_servis(p_kendaraan uuid, p_paket text) returns integer language sql stable as $$
  select last_service_km from public.maintenance_reminders
  where vehicle_id = p_kendaraan and catalog_id = pg_temp.paket(p_paket) $$;

select pg_temp.masuk('rina');
select pg_temp.cek((select count(*) = 2 and bool_and(last_service_km = 3900 and not is_manual and last_service_date is not null)
                    from public.maintenance_reminders where vehicle_id = '00000000-0000-4000-b000-000000000091'),
  'servis dealer selesai mencatat semua paket berkala');
select pg_temp.cek((select count(*) = 1 and bool_and(last_service_km = 14450 and catalog_id = pg_temp.paket('Ganti oli (motor)'))
                    from public.maintenance_reminders where vehicle_id = '00000000-0000-4000-b000-000000000094'),
  'servis berkala oleh mitra hanya mencatat paket yang dikerjakan');
select pg_temp.cek((select count(*) = 0 from public.maintenance_reminders r join public.service_catalog c on c.id = r.catalog_id
                    where c.interval_km is null or c.service_type <> 'routine'),
  'darurat dan derek tidak masuk pengingat');

-- Isian pelanggan: semua paket sekaligus, lalu satu paket saja.
select public.set_last_service('00000000-0000-4000-b000-000000000093', 5000);
select pg_temp.cek((select count(*) = 2 and bool_and(last_service_km = 5000 and is_manual and last_service_date is null)
                    from public.maintenance_reminders where vehicle_id = '00000000-0000-4000-b000-000000000093'),
  'pelanggan mengisi km servis terakhir untuk semua paket');
select public.set_last_service('00000000-0000-4000-b000-000000000093', 6000, current_date - 30, pg_temp.paket('Ganti oli (motor)'));
select pg_temp.cek(pg_temp.km_servis('00000000-0000-4000-b000-000000000093', 'Ganti oli (motor)') = 6000
               and pg_temp.km_servis('00000000-0000-4000-b000-000000000093', 'Servis berkala (motor)') = 5000,
  'isian satu paket tidak mengubah paket lain');
select public.set_last_service('00000000-0000-4000-b000-000000000091', 99);
select pg_temp.cek(pg_temp.km_servis('00000000-0000-4000-b000-000000000091', 'Ganti oli (motor)') = 3900,
  'isian pelanggan tidak menimpa catatan servis selesai');
select public.set_last_service('00000000-0000-4000-b000-000000000093', null, null, pg_temp.paket('Ganti oli (motor)'));
select pg_temp.cek(pg_temp.km_servis('00000000-0000-4000-b000-000000000093', 'Ganti oli (motor)') is null
               and pg_temp.km_servis('00000000-0000-4000-b000-000000000093', 'Servis berkala (motor)') = 5000,
  'isian pelanggan bisa dihapus per paket');
select public.set_last_service('00000000-0000-4000-b000-000000000091', null);
select pg_temp.cek((select count(*) = 2 from public.maintenance_reminders where vehicle_id = '00000000-0000-4000-b000-000000000091'),
  'menghapus isian tidak menghapus catatan servis selesai');

select pg_temp.harus_gagal($$select public.set_last_service('00000000-0000-4000-b000-000000000093', -1)$$, 'Isi km', 'km negatif ditolak');
select pg_temp.harus_gagal($$select public.set_last_service('00000000-0000-4000-b000-000000000093', 100, current_date + 5)$$,
  'tidak boleh lewat', 'tanggal servis di masa depan ditolak');
select pg_temp.harus_gagal($$select public.set_last_service('00000000-0000-4000-b000-000000000092', 100)$$,
  'tidak ditemukan', 'kendaraan orang lain tidak bisa diisi');
select pg_temp.harus_gagal($$update public.maintenance_reminders set last_service_km = 1$$, 'permission denied', 'pengingat tidak bisa diubah langsung');
select pg_temp.harus_gagal($$select public.record_service('00000000-0000-4000-b000-000000000093', null, 1, current_date)$$,
  'permission denied', 'pencatat otomatis tidak bisa dipanggil aplikasi');

-- Odometer yang diisi pelanggan ikut menentukan batas jatah gratis.
select pg_temp.keluar();
select pg_temp.cek(public.last_odometer('00000000-0000-4000-b000-000000000093') = 5000, 'isian pelanggan dihitung sebagai odometer terakhir');
-- Catatan lama tidak menimpa yang lebih baru; servis baru menimpa isian pelanggan.
select public.record_service('00000000-0000-4000-b000-000000000091', null, 1000, current_date - 90);
select pg_temp.cek(pg_temp.km_servis('00000000-0000-4000-b000-000000000091', 'Ganti oli (motor)') = 3900, 'catatan lama tidak menimpa yang baru');
select public.record_service('00000000-0000-4000-b000-000000000093', pg_temp.paket('Servis berkala (motor)'), 9000, current_date);
select pg_temp.cek((select last_service_km = 9000 and not is_manual from public.maintenance_reminders
                    where vehicle_id = '00000000-0000-4000-b000-000000000093' and catalog_id = pg_temp.paket('Servis berkala (motor)')),
  'servis selesai menggantikan isian pelanggan');

select pg_temp.masuk('sari');
select pg_temp.cek((select count(*) = 0 from public.maintenance_reminders where vehicle_id = '00000000-0000-4000-b000-000000000091'),
  'pengingat kendaraan orang lain tidak terlihat');

select pg_temp.keluar();
delete from public.vehicles where id = '00000000-0000-4000-b000-000000000093';
select pg_temp.cek((select count(*) = 0 from public.maintenance_reminders where vehicle_id = '00000000-0000-4000-b000-000000000093'),
  'pengingat ikut terhapus bersama kendaraannya');

-- 17. Mitra favorit -----------------------------------------------------------------
select pg_temp.keluar();
delete from public.favorites;
update public.profiles set is_online = true where id = pg_temp.u('joko');
update public.profiles set verification_status = 'suspended', is_online = false where id = pg_temp.u('dedi');
select pg_temp.masuk('sari');
select public.set_favorite(pg_temp.u('joko'), true);
select public.set_favorite(pg_temp.u('joko'), true);
select pg_temp.cek((select count(*) = 1 and bool_and(id = pg_temp.u('joko') and partner_type = 'bengkel' and is_available)
                    from public.my_favorites()),
  'pelanggan menyimpan mitra favorit, dua kali tetap satu, walau belum pernah memesan ke mitra itu');
select pg_temp.cek((select count(*) = 0 from public.profiles where id = pg_temp.u('joko')),
  'menyimpan favorit tidak membuka profil (nomor HP) mitra');
select pg_temp.harus_gagal($$select public.set_favorite(pg_temp.u('dedi'), true)$$, 'tidak bisa disimpan',
  'mitra yang belum terverifikasi tidak bisa jadi favorit');
select pg_temp.harus_gagal($$select public.set_favorite(pg_temp.u('rina'), true)$$, 'tidak bisa disimpan',
  'sesama pelanggan tidak bisa jadi favorit');
select pg_temp.harus_gagal($$insert into public.favorites (customer_id, partner_id) values (auth.uid(), pg_temp.u('budi'))$$,
  'permission denied', 'tabel favorit tidak bisa diisi langsung');
select pg_temp.harus_gagal($$delete from public.favorites$$, 'permission denied', 'tabel favorit tidak bisa dihapus langsung');

select pg_temp.masuk('rina');
select pg_temp.cek((select count(*) = 0 from public.my_favorites()) and (select count(*) = 0 from public.favorites),
  'favorit pelanggan lain tidak terlihat');
select public.set_favorite(pg_temp.u('joko'), false);
select pg_temp.masuk('joko');
select pg_temp.cek((select count(*) = 0 from public.favorites), 'mitra tidak melihat siapa yang memfavoritkannya');
select pg_temp.harus_gagal($$select public.set_favorite(pg_temp.u('budi'), true)$$, 'Hanya pelanggan',
  'mitra tidak bisa menyimpan favorit');

select pg_temp.keluar();
update public.profiles set is_online = false where id = pg_temp.u('joko');
select pg_temp.masuk('sari');
select pg_temp.cek((select count(*) = 1 and bool_and(not is_available) from public.my_favorites()),
  'melepas favorit hanya milik sendiri; favorit yang offline tetap tampil sebagai tidak tersedia');
select public.set_favorite(pg_temp.u('joko'), false);
select pg_temp.cek((select count(*) = 0 from public.my_favorites()), 'favorit bisa dilepas');
select public.set_favorite(pg_temp.u('joko'), true);
select pg_temp.keluar();
delete from public.dealer_bookings where customer_id = pg_temp.u('sari');
delete from public.orders where customer_id = pg_temp.u('sari');
delete from auth.users where id = pg_temp.u('sari');
select pg_temp.cek((select count(*) = 0 from public.favorites), 'favorit ikut terhapus bersama akunnya');

-- 18. Alamat tersimpan dan kontak darurat ---------------------------------------------
delete from public.saved_addresses;
delete from public.emergency_contacts;
select pg_temp.masuk('rina');
insert into public.saved_addresses (label, address, lat, lng) values ('Rumah', 'Jl. Contoh 1', -7.79, 110.37);
insert into public.emergency_contacts (name, phone) values ('Ibu', '081234567890');
select pg_temp.cek((select count(*) = 1 and bool_and(user_id = auth.uid()) from public.saved_addresses)
                   and (select count(*) = 1 and bool_and(user_id = auth.uid()) from public.emergency_contacts),
  'alamat dan kontak darurat otomatis tercatat atas nama yang login');
update public.saved_addresses set label = 'Kos';
select pg_temp.cek((select bool_and(label = 'Kos') from public.saved_addresses), 'pemilik mengubah alamatnya');
select pg_temp.harus_gagal($$insert into public.saved_addresses (user_id, label, lat, lng) values (pg_temp.u('budi'), 'X', 0, 0)$$,
  'row-level security', 'tidak bisa menyimpan alamat atas nama orang lain');
select pg_temp.harus_gagal($$update public.emergency_contacts set user_id = pg_temp.u('budi')$$,
  'row-level security', 'kontak darurat tidak bisa dipindah ke orang lain');
select pg_temp.harus_gagal($$insert into public.saved_addresses (label, lat, lng) values ('  ', 0, 0)$$,
  'check constraint', 'nama alamat wajib diisi');
select pg_temp.harus_gagal($$insert into public.saved_addresses (label, lat, lng) values ('X', 100, 0)$$,
  'check constraint', 'titik alamat harus masuk akal');
select pg_temp.harus_gagal($$insert into public.emergency_contacts (name, phone) values ('X', '12345')$$,
  'check constraint', 'nomor kontak darurat harus nomor HP');
insert into public.emergency_contacts (name, phone) values ('Kakak', '+6281234567891'), ('Adik', '081234567892');
select pg_temp.harus_gagal($$insert into public.emergency_contacts (name, phone) values ('Teman', '081234567893')$$,
  'Maksimal 3 kontak', 'kontak darurat paling banyak tiga');
insert into public.saved_addresses (label, lat, lng) select 'A' || n, 0, 0 from generate_series(1, 9) n;
select pg_temp.harus_gagal($$insert into public.saved_addresses (label, lat, lng) values ('Lebih', 0, 0)$$,
  'Maksimal 10 alamat', 'alamat tersimpan paling banyak sepuluh');

select pg_temp.masuk('budi');
select pg_temp.cek((select count(*) = 0 from public.saved_addresses) and (select count(*) = 0 from public.emergency_contacts),
  'mitra tidak melihat alamat dan kontak pelanggan');
delete from public.saved_addresses;
delete from public.emergency_contacts;
select pg_temp.masuk('admin');
select pg_temp.cek((select count(*) = 0 from public.saved_addresses) and (select count(*) = 0 from public.emergency_contacts),
  'admin pun tidak melihat alamat dan kontak darurat');
select pg_temp.masuk('rina');
select pg_temp.cek((select count(*) = 10 from public.saved_addresses) and (select count(*) = 3 from public.emergency_contacts),
  'orang lain tidak bisa menghapus alamat dan kontak');
delete from public.emergency_contacts where name = 'Adik';
select pg_temp.cek((select count(*) = 2 from public.emergency_contacts), 'pemilik menghapus kontak daruratnya');

-- 19. Perbaikan QA -----------------------------------------------------------------
-- 19.1 Harga, jarak, dan isian order dihitung/diperiksa server.
select pg_temp.keluar();
update public.orders set status = 'cancelled' where status not in ('completed', 'cancelled');
delete from public.partner_presence;
insert into public.partner_presence (partner_id, lat, lng)
select id, -7.7719, 110.3700 from public.profiles
where role = 'partner' and verification_status = 'verified';   -- 1,6 km dari titik pesanan
update public.profiles set is_online = true, is_probation = false, vehicle_types = '{motor,mobil}', service_radius_km = 10
where role = 'partner' and verification_status = 'verified';

-- Order dengan isian bebas, seperti aplikasi yang dimodifikasi.
create function pg_temp.isi(p_simpan text, p_paket text, p_isi jsonb default '{}') returns void language plpgsql as $$
declare
  v public.orders%rowtype;
begin
  v := jsonb_populate_record(null::public.orders, jsonb_build_object(
         'id', gen_random_uuid(), 'customer_id', auth.uid(), 'package_id', pg_temp.paket(p_paket),
         'service_type', (select service_type from public.service_catalog where name = p_paket),
         'pickup_lat', -7.7830, 'pickup_lng', 110.3700, 'distance_km', 1.6, 'estimated_price', 1) || p_isi);
  insert into public.orders (id, customer_id, partner_id, service_type, package_id, pickup_lat, pickup_lng,
                             pickup_address, dropoff_lat, dropoff_lng, distance_km, estimated_price,
                             payment_method, scheduled_at, issue_description, issue_photo_path, created_at,
                             proposed_price, price_status, customer_name)
  values (v.id, v.customer_id, v.partner_id, v.service_type, v.package_id, v.pickup_lat, v.pickup_lng,
          v.pickup_address, v.dropoff_lat, v.dropoff_lng, v.distance_km, v.estimated_price,
          v.payment_method, v.scheduled_at, v.issue_description, v.issue_photo_path, v.created_at,
          v.proposed_price, v.price_status, v.customer_name);
  perform pg_temp.simpan(p_simpan, v.id);
end;
$$;
create function pg_temp.lihat(p_order text) returns public.orders language sql stable as $$
  select * from public.orders where id = pg_temp.id(p_order);
$$;
create function pg_temp.batalkan(p_order text) returns void language sql as $$
  select public.cancel_order(pg_temp.id(p_order), 'tes');
$$;

select pg_temp.masuk('rina');
select pg_temp.isi('q1', 'Ban bocor (motor)', '{"payment_method": "digital", "created_at": "2001-01-01",
  "proposed_price": 9000000, "price_status": "approved", "customer_name": "Palsu"}'
  || jsonb_build_object('issue_description', repeat('a', 9000), 'pickup_address', repeat('b', 9000)));
select pg_temp.cek((select estimated_price = 31000 and held_amount = 31000 from pg_temp.lihat('q1')),
  'estimasi Rp1 dari aplikasi diganti hitungan server, dana ditahan mengikutinya');
select pg_temp.cek((select created_at = now() and proposed_price is null and price_status is null
    and customer_name is null and char_length(issue_description) = 500 and char_length(pickup_address) = 300
  from pg_temp.lihat('q1')), 'waktu, harga ajuan, dan nama tidak bisa dipalsukan; teks panjang dipotong');
select pg_temp.harus_gagal($$select pg_temp.isi('x', 'Aki soak (motor)')$$,
  'masih punya pesanan', 'satu Darurat/Derek berjalan per pelanggan');
select pg_temp.harus_gagal($$select pg_temp.isi('x', 'Derek motor', '{"dropoff_lat": -7.76, "dropoff_lng": 110.38}')$$,
  'masih punya pesanan', 'derek biasa juga ditolak selagi darurat berjalan');
select pg_temp.batalkan('q1');

select pg_temp.isi('q2', 'Ban bocor (motor)', '{"distance_km": -500}');
select pg_temp.cek((select distance_km = 1.6 and estimated_price = 31000 from pg_temp.lihat('q2')),
  'jarak negatif diganti jarak mitra terdekat menurut server');
select pg_temp.batalkan('q2');
select pg_temp.isi('q3', 'Ban bocor (motor)', '{"distance_km": 2.4}');
select pg_temp.cek((select distance_km = 2.4 and estimated_price = 34000 from pg_temp.lihat('q3')),
  'selisih jarak yang wajar dipertahankan: pelanggan membayar angka yang ia lihat');
select pg_temp.batalkan('q3');
select pg_temp.isi('q4', 'Ban bocor (motor)', '{"pickup_lat": 1.5, "pickup_lng": 124.8, "distance_km": 9999}');
select pg_temp.cek((select distance_km = 20 from pg_temp.lihat('q4')),
  'tanpa mitra di sekitar, jarak dari aplikasi dibatasi 20 km');
select pg_temp.batalkan('q4');
select pg_temp.isi('q5', 'Derek motor', '{"dropoff_lat": -7.76, "dropoff_lng": 110.38, "distance_km": 0.1}');
select pg_temp.cek((select distance_km = 3.6 and estimated_price = c.base_price + 3.6 * c.price_per_km
  from pg_temp.lihat('q5') o join public.service_catalog c on c.id = o.package_id),
  'harga derek dihitung dari dua titik di peta');
select pg_temp.batalkan('q5');
select pg_temp.harus_gagal($$select pg_temp.isi('x', 'Derek motor', '{"dropoff_lat": 40, "dropoff_lng": 10}')$$,
  'terlalu jauh', 'tujuan derek dibatasi 300 km');
select pg_temp.harus_gagal($$select pg_temp.isi('x', 'Derek motor')$$, 'tujuan derek', 'derek wajib punya tujuan');
select pg_temp.harus_gagal($$select pg_temp.isi('x', 'Ban bocor (motor)', '{"pickup_lat": 999}')$$,
  'Lokasi pesanan tidak valid', 'lintang 999 ditolak');
select pg_temp.harus_gagal($$select pg_temp.isi('x', 'Ban bocor (motor)', '{"issue_photo_path": "order-lain/issue-1.jpg"}')$$,
  'Foto tidak valid', 'foto kendala hanya di folder ordernya sendiri');

create function pg_temp.servis(p_simpan text, p_kapan interval) returns void language sql as $$
  select pg_temp.isi(p_simpan, 'Ganti oli (motor)',
    jsonb_build_object('partner_id', pg_temp.u('budi'), 'scheduled_at', now() + p_kapan));
$$;
select pg_temp.harus_gagal($$select pg_temp.servis('x', '-1 day')$$, 'Jadwal servis', 'jadwal di masa lalu ditolak');
select pg_temp.harus_gagal($$select pg_temp.servis('x', '400 days')$$, 'Jadwal servis', 'jadwal terlalu jauh ditolak');
select pg_temp.servis('q6', '2 days');
select pg_temp.cek((select estimated_price = c.base_price + 10000 and customer_name is not null and partner_name = 'Budi Santoso'
  from pg_temp.lihat('q6') o join public.service_catalog c on c.id = o.package_id),
  'servis berkala: harga paket + biaya kunjungan, nama kedua pihak tercatat');
select pg_temp.batalkan('q6');

-- 19.2 Mitra hanya melihat order di radiusnya dan sesuai jenis kendaraannya.
select pg_temp.isi('r1', 'Ban bocor (motor)');
select pg_temp.masuk('budi');
select pg_temp.cek((select customer_name is null and id is not null from pg_temp.lihat('r1')),
  'mitra di sekitar melihat order, tanpa nama pelanggan');
select pg_temp.keluar();
update public.partner_presence set lat = -7.5 where partner_id = pg_temp.u('budi');
delete from public.partner_presence where partner_id = pg_temp.u('slamet');
update public.profiles set vehicle_types = '{mobil}' where id = pg_temp.u('joko');
select pg_temp.masuk('budi');
select pg_temp.cek(pg_temp.terlihat('r1') = 0, 'order di luar radius tidak terlihat');
select pg_temp.harus_gagal(format('select public.accept_order(%L)', pg_temp.id('r1')),
  'di luar radius', 'order di luar radius tidak bisa diterima');
select pg_temp.masuk('slamet');
select pg_temp.cek(pg_temp.terlihat('r1') = 0, 'tanpa posisi, mitra tidak melihat lokasi pelanggan');
select pg_temp.masuk('joko');
select pg_temp.cek(pg_temp.terlihat('r1') = 0, 'mitra mobil tidak melihat order motor');
select pg_temp.harus_gagal(format('select public.accept_order(%L)', pg_temp.id('r1')),
  'jenis kendaraan', 'mitra mobil tidak bisa menerima order motor');
select pg_temp.keluar();
update public.partner_presence set lat = -7.7719 where partner_id = pg_temp.u('budi');

-- 19.3 Foto bukti harus ada, harga jauh di atas estimasi harus disetujui.
select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('r1'));
select pg_temp.cek((select customer_name is not null and partner_name = 'Budi Santoso' from pg_temp.lihat('r1')),
  'nama kedua pihak tercatat saat order diterima');
select public.update_order_status(pg_temp.id('r1'), 'on_the_way');
create function pg_temp.selesai(p_order text, p_harga integer, p_foto text default null) returns public.orders language sql as $$
  select public.update_order_status(pg_temp.id(p_order), 'completed', p_harga, coalesce(p_foto, pg_temp.bukti(p_order)));
$$;
create function pg_temp.ajukan(p_order text, p_harga integer, p_alasan text default 'Ban dalam harus diganti')
returns public.orders language sql as $$
  select public.propose_price(pg_temp.id(p_order), p_harga, p_alasan);
$$;
create function pg_temp.jawab(p_order text, p_setuju boolean) returns public.orders language sql as $$
  select public.respond_price(pg_temp.id(p_order), p_setuju);
$$;
select pg_temp.harus_gagal($$select pg_temp.ajukan('r1', 200000)$$,
  'sedang dikerjakan', 'harga belum bisa diajukan sebelum kendaraan dikerjakan');
select public.update_order_status(pg_temp.id('r1'), 'in_progress');
select pg_temp.harus_gagal(
  format($$select pg_temp.selesai('r1', 31000, %L)$$, pg_temp.id('r1')::text || '/proof-tidak-ada.jpg'),
  'belum terunggah', 'foto bukti yang berkasnya tidak ada ditolak');
select pg_temp.harus_gagal($$select pg_temp.selesai('r1', 31000, 'contoh/bukti.jpg')$$,
  'belum terunggah', 'foto dari folder lain ditolak');
select pg_temp.cek(public.price_limit(31000) = 81000 and public.price_limit(200000) = 300000,
  'batas harga: estimasi + Rp50.000 atau 1,5 kali');
select pg_temp.harus_gagal($$select pg_temp.selesai('r1', 81001)$$,
  'persetujuan pelanggan', 'harga jauh di atas estimasi butuh persetujuan');
select pg_temp.harus_gagal($$select pg_temp.ajukan('r1', 81000)$$,
  'tidak perlu persetujuan', 'harga wajar tidak perlu diajukan');
select pg_temp.harus_gagal($$select pg_temp.ajukan('r1', 200000, '  ')$$, 'Tulis alasan', 'ajuan harga wajib punya alasan');
select pg_temp.harus_gagal($$select pg_temp.ajukan('r1', 100000000)$$, 'terlalu besar', 'ajuan harga di bawah Rp100 juta');
select pg_temp.cek((select price_status = 'pending' and proposed_price = 200000 from pg_temp.ajukan('r1', 200000)),
  'mitra mengajukan harga: menunggu pelanggan');
select pg_temp.harus_gagal($$select pg_temp.ajukan('r1', 300000)$$, 'sudah diajukan', 'ajuan kedua menunggu jawaban pertama');
select pg_temp.harus_gagal($$select pg_temp.jawab('r1', true)$$, 'Hanya pelanggan', 'mitra tidak bisa menyetujui harganya sendiri');
select pg_temp.harus_gagal($$select pg_temp.selesai('r1', 31000)$$, 'soal harga', 'order tidak ditutup selagi menunggu jawaban');
select pg_temp.harus_gagal($$select pg_temp.sarankan('r1')$$, 'soal harga', 'derek tidak disarankan selagi menunggu jawaban harga');
select pg_temp.cek((select price_status is null and proposed_price is null from pg_temp.jawab('r1', false)),
  'mitra menarik ajuannya');
select pg_temp.ajukan('r1', 200000);
select pg_temp.masuk('joko');
select pg_temp.harus_gagal($$select pg_temp.jawab('r1', true)$$, 'tidak ditemukan', 'orang lain tidak bisa menjawab harga');
select pg_temp.masuk('rina');
select pg_temp.cek((select price_status = 'rejected' from pg_temp.jawab('r1', false)), 'pelanggan menolak harga');
select pg_temp.harus_gagal($$select pg_temp.jawab('r1', true)$$, 'tidak berlaku', 'ajuan yang sudah dijawab tidak bisa dijawab lagi');
select pg_temp.masuk('budi');
select pg_temp.harus_gagal($$select pg_temp.selesai('r1', 200000)$$, 'persetujuan pelanggan', 'harga yang ditolak tidak bisa dipakai');
select pg_temp.ajukan('r1', 150000);
select pg_temp.masuk('rina');
select pg_temp.cek((select price_status = 'approved' from pg_temp.jawab('r1', true)), 'pelanggan menyetujui harga');
select pg_temp.masuk('budi');
select pg_temp.harus_gagal($$select pg_temp.selesai('r1', 150001)$$, 'persetujuan pelanggan', 'tidak boleh melebihi harga yang disetujui');
select pg_temp.cek((select status = 'completed' and final_price = 150000 from pg_temp.selesai('r1', 150000)),
  'selesai dengan harga yang disetujui');

-- 19.4 Nomor HP lawan order tertutup lagi setelah 7 hari.
create function pg_temp.hp(p_nama text) returns bigint language sql stable as $$
  select count(*) from public.profiles where id = pg_temp.u(p_nama) and phone is not null;
$$;
select pg_temp.cek(pg_temp.hp('rina') = 1, 'nomor HP pelanggan masih terbaca tepat setelah selesai');
select pg_temp.keluar();
alter table public.orders disable trigger orders_set_updated_at;
update public.orders set updated_at = now() - interval '8 days', completed_at = completed_at - interval '8 days'
where customer_id = pg_temp.u('rina') and status in ('completed', 'cancelled');
alter table public.orders enable trigger orders_set_updated_at;
select pg_temp.masuk('budi');
select pg_temp.cek(pg_temp.hp('rina') = 0, 'nomor HP pelanggan tertutup setelah 7 hari');
select pg_temp.cek((select customer_name is not null from pg_temp.lihat('r1')), 'riwayat tetap punya nama pelanggan');
select pg_temp.masuk('rina');
select pg_temp.cek(pg_temp.hp('budi') = 0, 'nomor HP mitra tertutup setelah 7 hari');

-- 19.5 Pendaftaran: nomor HP dan nama dirapikan, persetujuan dicatat.
select pg_temp.keluar();
create function pg_temp.daftar(p_id uuid, p_meta jsonb) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
          'tes.' || right(p_id::text, 4) || '@montirgo.test', p_meta, now(), now());
$$;
select pg_temp.daftar('00000000-0000-4000-a000-0000000000b1', jsonb_build_object('full_name', '  ' || repeat('n', 500),
  'phone', '0812-3456 7890', 'consent_version', 'v1.0'));
select pg_temp.daftar('00000000-0000-4000-a000-0000000000b2', '{"full_name": "Tes Baru", "phone": "<script>"}');
select pg_temp.cek((select char_length(full_name) = 100 and phone = '081234567890' and consent_version = 'v1.0' and consent_at = now()
  from public.profiles where id = '00000000-0000-4000-a000-0000000000b1'), 'nama dipotong, nomor HP dirapikan, persetujuan tercatat');
select pg_temp.cek((select phone is null and consent_at is null from public.profiles where id = '00000000-0000-4000-a000-0000000000b2'),
  'nomor HP yang bukan nomor dikosongkan');
select pg_temp.masuk_id('00000000-0000-4000-a000-0000000000b2');
select pg_temp.harus_gagal($$update public.profiles set full_name = repeat('x', 101) where id = auth.uid()$$,
  'profiles_isi_wajar', 'nama terlalu panjang ditolak');
select pg_temp.harus_gagal($$update public.profiles set consent_at = now() where id = auth.uid()$$,
  'hanya bisa diubah admin', 'catatan persetujuan tidak bisa diubah');

-- 19.6 Hapus akun.
select pg_temp.masuk('rina');
select pg_temp.harus_gagal('select public.delete_my_account()', 'Akun contoh', 'akun demo tidak bisa dihapus');
select pg_temp.keluar();
update public.profiles set is_demo = false where id in (pg_temp.u('rina'), pg_temp.u('budi'));
select pg_temp.harus_gagal($$delete from public.profiles where id = pg_temp.u('rina')$$, 'foreign key', 'profil dengan riwayat tidak bisa dihapus mentah');
update public.dealer_bookings set status = 'cancelled' where customer_id = pg_temp.u('rina');
update public.orders set payment_status = 'paid' where customer_id = pg_temp.u('rina') and status = 'completed';
update public.orders set status = 'cancelled'
where customer_id = pg_temp.u('rina') and status not in ('completed', 'cancelled');
select pg_temp.masuk('rina');
select pg_temp.isi('h1', 'Ban bocor (motor)');
select pg_temp.harus_gagal('select public.delete_my_account()', 'masih ada pesanan', 'akun dengan pesanan berjalan tidak bisa dihapus');
select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('h1'));
select pg_temp.harus_gagal('select public.delete_my_account()', 'masih ada pesanan', 'mitra yang menangani order juga');
select pg_temp.masuk('rina');
insert into storage.objects (bucket_id, name) values ('order-photos', pg_temp.id('h1') || '/chat-1.jpg'), ('order-photos', pg_temp.id('h1') || '/lain.jpg');
select pg_temp.kirim('h1', 'Rumah saya cat biru', pg_temp.id('h1') || '/chat-1.jpg');
select set_config('storage.allow_delete_query', 'true', true);   -- Supabase memblokir hapus lewat SQL secara bawaan
delete from storage.objects where name = pg_temp.id('h1') || '/chat-1.jpg';
select pg_temp.cek((select count(*) = 2 from storage.objects where name like pg_temp.id('h1') || '/%'),
  'foto order yang masih berjalan tidak bisa dihapus');
select pg_temp.batalkan('h1');
select pg_temp.masuk('budi');
delete from storage.objects where name like pg_temp.id('h1') || '/%';
select pg_temp.masuk('rina');
delete from storage.objects where name like pg_temp.id('h1') || '/%';
select pg_temp.cek((select array_agg(name) = array[pg_temp.id('h1') || '/lain.jpg'] from storage.objects where name like pg_temp.id('h1') || '/%'),
  'setelah berakhir, hanya foto kirimannya sendiri yang bisa dihapus');
select pg_temp.cek(public.delete_account_blocker() is null, 'tidak ada halangan lagi');
select public.delete_my_account();
select pg_temp.keluar();
select pg_temp.cek((select full_name = 'Akun dihapus' and phone is null and deleted_at is not null from public.profiles where id = pg_temp.u('rina'))
  and not exists (select 1 from auth.users where id = pg_temp.u('rina')), 'akun dihapus, profil disamarkan');
select pg_temp.cek(not exists (select 1 from public.vehicles where user_id = pg_temp.u('rina'))
  and not exists (select 1 from public.saved_addresses where user_id = pg_temp.u('rina'))
  and not exists (select 1 from public.emergency_contacts where user_id = pg_temp.u('rina')),
  'kendaraan, alamat, dan kontak darurat ikut terhapus');
select pg_temp.cek((select count(*) > 3 and bool_and(pickup_address is null and issue_description is null
    and issue_photo_path is null and coalesce(customer_name, 'Akun dihapus') = 'Akun dihapus' and pickup_lat = round(pickup_lat::numeric, 2))
  from public.orders where customer_id = pg_temp.u('rina')), 'catatan transaksi tetap ada tanpa identitas');
select pg_temp.cek((select bool_and(body = '(pesan dihapus)' and photo_path is null) from public.messages where sender_id = pg_temp.u('rina')),
  'isi chat dihapus');
select pg_temp.cek((select final_price = 150000 and partner_name = 'Budi Santoso' from pg_temp.lihat('r1')),
  'mitra tetap punya catatan pendapatannya');

select pg_temp.masuk('budi');
select public.delete_my_account();
select pg_temp.keluar();
select pg_temp.cek((select verification_status = 'suspended' and not is_online and phone is null from public.profiles where id = pg_temp.u('budi'))
  and not exists (select 1 from public.partner_presence where partner_id = pg_temp.u('budi')),
  'akun mitra dihapus: tidak bisa menerima order, posisinya hilang');
select pg_temp.masuk_id('00000000-0000-4000-a000-0000000000b1');
select public.delete_my_account();
select pg_temp.keluar();
select pg_temp.cek(not exists (select 1 from public.profiles where id = '00000000-0000-4000-a000-0000000000b1'),
  'akun tanpa transaksi hilang seluruhnya');
delete from auth.users where id = '00000000-0000-4000-a000-0000000000b2';
select pg_temp.cek(not exists (select 1 from public.profiles where id = '00000000-0000-4000-a000-0000000000b2'),
  'akun yang dihapus dari dashboard juga dibersihkan');
select pg_temp.masuk('admin');
select pg_temp.harus_gagal('select public.delete_my_account()', 'Akun admin', 'akun admin tidak bisa dihapus dari aplikasi');
select pg_temp.keluar();
set local role anon;
select pg_temp.harus_gagal('select public.delete_my_account()', 'permission denied', 'hapus akun hanya untuk yang sudah login');
reset role;

select pg_temp.keluar();
select 'SEMUA TES LULUS' as hasil;

rollback;
