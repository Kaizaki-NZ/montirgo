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
  format($$select public.update_order_status(%L, 'completed', null, 'x/bukti.jpg')$$, pg_temp.id('darurat')),
  'harga final', 'selesai wajib harga final');

select pg_temp.cek(
  (select final_price = 35000 and platform_fee = 3500 and partner_earning = 31500
          and completed_at is not null and payment_status = 'paid'
   from public.update_order_status(pg_temp.id('darurat'), 'completed', 35000,
                                   pg_temp.id('darurat')::text || '/proof-1.jpg')),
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
select pg_temp.masuk('rina');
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
select pg_temp.masuk('budi');
select public.accept_order(pg_temp.id('berkala2'));
select public.update_order_status(pg_temp.id('berkala2'), 'on_the_way');
select public.update_order_status(pg_temp.id('berkala2'), 'in_progress');
select pg_temp.harus_gagal(
  format($$select public.update_order_status(%L, 'completed', 70000, 'x/bukti.jpg')$$, pg_temp.id('berkala2')),
  'odometer', 'servis berkala wajib odometer saat selesai');
select pg_temp.cek(
  (select odometer_km = 14450
   from public.update_order_status(pg_temp.id('berkala2'), 'completed', 70000, 'x/bukti.jpg', 14450)),
  'servis berkala selesai dengan odometer');


-- -----------------------------------------------------------------------------
-- 10. Masa percobaan mitra
-- -----------------------------------------------------------------------------
select pg_temp.keluar();
update public.profiles set is_probation = true where id = pg_temp.u('slamet');

select pg_temp.masuk('rina');
select pg_temp.buat_order('berat', 'Mogok / mesin mati (motor)');
select pg_temp.buat_order('ringan2', 'Ban bocor (motor)');
select pg_temp.buat_order('ringan3', 'Ban bocor (motor)');
select pg_temp.buat_order('ringan4', 'Ban bocor (motor)');

select pg_temp.masuk('slamet');
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('berat')),
  'layanan ringan', 'masa percobaan: tidak bisa menerima layanan berat');
-- Slamet sudah menerima 'darurat2' hari ini (bagian 7), jadi ini order ke-2 dan ke-3.
select public.accept_order(pg_temp.id('ringan2'));
select public.accept_order(pg_temp.id('ringan3'));
select pg_temp.harus_gagal(
  format('select public.accept_order(%L)', pg_temp.id('ringan4')),
  'Batas 3 order', 'masa percobaan: maksimal 3 order per hari');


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

select pg_temp.cek(
  public.demo_place_near_me(-6.2000, 106.8166) >= 5,
  'demo_place_near_me memindahkan mitra contoh');
select pg_temp.keluar();
select pg_temp.cek(
  (select bool_and(public.haversine_km(-6.2000, 106.8166, pp.lat, pp.lng) between 0.45 and 3.05)
   from public.partner_presence pp join public.profiles p on p.id = pp.partner_id
   where p.is_demo),
  'mitra contoh berada 0,5–3 km dari posisi pemanggil');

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
  v_order := public.update_order_status(pg_temp.id(p_order), 'completed', p_harga, 'x/bukti.jpg');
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
  $$select pg_temp.buat_digital('x', null)$$,
  'Estimasi biaya belum ada', 'digital wajib punya estimasi');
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
  format($$select public.update_order_status(%L, 'completed', 31000, 'x/bukti.jpg')$$, pg_temp.id('naik1')),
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
   from public.update_order_status(pg_temp.id('naik1'), 'completed', 90000, 'x/bukti.jpg')),
  'order yang dieskalasi ditagih biaya cek, bukan harga isian mitra');

-- -----------------------------------------------------------------------------
-- Chat per order
-- -----------------------------------------------------------------------------
create function pg_temp.kirim(p_order text, p_isi text, p_foto text default null)
returns public.messages language sql as $$
  select public.send_message(gen_random_uuid(), pg_temp.id(p_order), p_isi, p_foto);
$$;

select pg_temp.masuk('rina');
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

select pg_temp.keluar();
select 'SEMUA TES LULUS' as hasil;

rollback;
