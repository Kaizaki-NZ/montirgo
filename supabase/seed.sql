-- =============================================================================
-- MontirGo — data contoh untuk demo (M1)
-- =============================================================================
-- Jalankan SETELAH schema.sql, sekali saja, di proyek yang masih kosong.
--
-- KATA SANDI TIDAK BOLEH MASUK REPO (repo ini publik). Cara pakai:
--   1. Salin file ini menjadi supabase/seed.local.sql (sudah ada di .gitignore).
--   2. Di seed.local.sql, ganti GANTI_SANDI_DEMO dan GANTI_SANDI_ADMIN di
--      bagian 0 dengan kata sandi asli.
--   3. Jalankan seed.local.sql di SQL Editor.
-- Bila placeholder belum diganti, skrip berhenti dengan pesan error.
--
-- Kata sandi demo sama dengan DEMO_PASSWORD di env.json aplikasi (tombol
-- Demo Pelanggan / Demo Mitra). Kata sandi admin hanya diketahui pemilik proyek.
--
-- Koordinat di bawah hanya sementara (sekitar Yogyakarta). Saat Demo Pelanggan
-- login, aplikasi memanggil demo_place_near_me() yang memindahkan mitra contoh
-- ke sekitar posisi HP, jadi demo bisa di mana saja.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 0. Kata sandi (ganti di seed.local.sql)
-- -----------------------------------------------------------------------------
create temporary table seed_config on commit drop as
select 'GANTI_SANDI_DEMO'::text  as sandi_demo,
       'GANTI_SANDI_ADMIN'::text as sandi_admin;

do $$
declare
  v seed_config%rowtype;
begin
  select * into v from seed_config;
  if v.sandi_demo like 'GANTI_%' or v.sandi_admin like 'GANTI_%' then
    raise exception 'Ganti kata sandi di bagian 0 dulu (pakai salinan seed.local.sql, jangan di-commit).';
  end if;
  if length(v.sandi_demo) < 8 or length(v.sandi_admin) < 8 then
    raise exception 'Kata sandi minimal 8 karakter.';
  end if;
end;
$$;


-- -----------------------------------------------------------------------------
-- 1. Fungsi bantu sementara: membuat akun Supabase Auth lewat SQL
-- -----------------------------------------------------------------------------
-- Mengisi auth.users + auth.identities seperti saat orang mendaftar dengan
-- email & kata sandi. Trigger handle_new_user otomatis membuat baris profiles.
-- Kolom token diisi '' (bukan NULL) karena layanan Auth Supabase menolak NULL.
-- Fungsi ini ada di skema pg_temp, jadi hilang sendiri setelah skrip selesai.
create function pg_temp.buat_akun(p_id uuid, p_email text, p_sandi text, p_meta jsonb)
returns void
language plpgsql
as $$
begin
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change, email_change_token_new
  ) values (
    '00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
    p_email, extensions.crypt(p_sandi, extensions.gen_salt('bf')), now(),
    '{"provider": "email", "providers": ["email"]}'::jsonb, p_meta, now(), now(),
    '', '', '', ''
  );

  insert into auth.identities (
    id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
  ) values (
    gen_random_uuid(), p_id, p_id::text,
    jsonb_build_object('sub', p_id::text, 'email', p_email, 'email_verified', true),
    'email', now(), now(), now()
  );
end;
$$;


-- -----------------------------------------------------------------------------
-- 2. Akun
-- -----------------------------------------------------------------------------
-- UUID sengaja dibuat tetap supaya mudah dikenali dan dipakai di tests.sql.
--   ...0001 Demo Pelanggan   ...0002 Demo Mitra (montir)   ...0003 Demo Derek
--   ...0004 Admin            ...0005 mitra menunggu verifikasi
--   ...0011–0013 mitra contoh (tidak untuk login: kata sandinya acak)
-- Domain .test memang khusus untuk pengujian, tidak pernah dikirimi email.

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000001', 'demo.pelanggan@montirgo.test',
  (select sandi_demo from seed_config),
  '{"full_name": "Rina Wulandari", "phone": "081200000001", "role": "customer"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000002', 'demo.mitra@montirgo.test',
  (select sandi_demo from seed_config),
  '{"full_name": "Budi Santoso", "phone": "081200000002", "role": "partner", "partner_type": "montir"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000003', 'demo.derek@montirgo.test',
  (select sandi_demo from seed_config),
  '{"full_name": "Agus Pratama", "phone": "081200000003", "role": "partner", "partner_type": "towing"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000004', 'admin@montirgo.test',
  (select sandi_admin from seed_config),
  '{"full_name": "Admin MontirGo"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000005', 'mitra.baru@montirgo.test',
  (select sandi_demo from seed_config),
  '{"full_name": "Dedi Kurniawan", "phone": "081200000005", "role": "partner", "partner_type": "montir"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000011', 'contoh.slamet@montirgo.test',
  gen_random_uuid()::text,
  '{"full_name": "Slamet Riyadi", "role": "partner", "partner_type": "montir"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000012', 'contoh.joko@montirgo.test',
  gen_random_uuid()::text,
  '{"full_name": "Bengkel Joko Maju", "role": "partner", "partner_type": "bengkel"}');

select pg_temp.buat_akun('00000000-0000-4000-a000-000000000013', 'contoh.hendra@montirgo.test',
  gen_random_uuid()::text,
  '{"full_name": "Hendra Gunawan", "role": "partner", "partner_type": "montir"}');

-- Admin tidak bisa dibuat dari aplikasi (handle_new_user memaksa 'customer'),
-- jadi perannya diubah di sini.
update public.profiles set role = 'admin' where id = '00000000-0000-4000-a000-000000000004';

-- Pelanggan demo.
update public.profiles set is_demo = true where id = '00000000-0000-4000-a000-000000000001';

-- Mitra terverifikasi & online. Demo Mitra dan Demo Derek ikut is_demo supaya
-- ikut dipindah ke dekat Demo Pelanggan.
update public.profiles
set verification_status = 'verified',
    verified_at         = now() - interval '60 days',
    is_online           = true,
    is_demo             = true
where id in ('00000000-0000-4000-a000-000000000002', '00000000-0000-4000-a000-000000000003',
             '00000000-0000-4000-a000-000000000011', '00000000-0000-4000-a000-000000000012',
             '00000000-0000-4000-a000-000000000013');

update public.profiles set vehicle_types = '{motor}', service_radius_km = 8
where id = '00000000-0000-4000-a000-000000000011';
update public.profiles set vehicle_types = '{mobil}', service_radius_km = 15
where id = '00000000-0000-4000-a000-000000000013';

-- Contoh pengajuan yang menunggu verifikasi (supaya layar admin punya isi).
update public.profiles set verification_status = 'pending_verification'
where id = '00000000-0000-4000-a000-000000000005';


-- -----------------------------------------------------------------------------
-- 3. Katalog layanan & tarif (angka desain sendiri, desain teknis bagian 4)
-- -----------------------------------------------------------------------------
-- Interval km adalah contoh; perlu dicek ke buku pedoman kendaraan.
insert into public.service_catalog
  (service_type, vehicle_type, name, description, base_price, price_per_km, is_light, interval_km)
values
  ('emergency', 'motor', 'Ban bocor (motor)',         'Tambal atau ganti ban dalam di lokasi', 25000,  3000, true,  null),
  ('emergency', 'motor', 'Aki soak (motor)',          'Cek dan jumper aki, ganti bila perlu',  40000,  3000, true,  null),
  ('emergency', 'motor', 'Mogok / mesin mati (motor)','Diagnosa dan perbaikan ringan',         50000,  3000, false, null),
  ('emergency', 'mobil', 'Ban bocor (mobil)',         'Pasang ban serep atau tambal',          50000,  3000, true,  null),
  ('emergency', 'mobil', 'Aki soak (mobil)',          'Jumper aki, ganti bila perlu',          75000,  3000, true,  null),
  ('emergency', 'mobil', 'Mogok / mesin mati (mobil)','Diagnosa dan perbaikan ringan',         100000, 3000, false, null),
  ('routine',   'motor', 'Ganti oli (motor)',         'Ganti oli mesin, cek rem & rantai',     60000,  0,    true,  2000),
  ('routine',   'motor', 'Servis berkala (motor)',    'Servis rutin lengkap',                  90000,  0,    false, 4000),
  ('routine',   'mobil', 'Ganti oli (mobil)',         'Ganti oli mesin & filter oli',          150000, 0,    true,  5000),
  ('routine',   'mobil', 'Servis berkala (mobil)',    'Servis rutin lengkap',                  350000, 0,    false, 10000),
  ('towing',    'motor', 'Derek motor',               'Angkut motor ke bengkel tujuan',        150000, 15000, false, null),
  ('towing',    'mobil', 'Derek mobil',               'Angkut mobil ke bengkel tujuan',        150000, 15000, false, null);


-- -----------------------------------------------------------------------------
-- 4. Layanan tiap mitra
-- -----------------------------------------------------------------------------
-- Demo Mitra (Budi) & Bengkel Joko: semua layanan darurat & servis berkala.
insert into public.partner_services (partner_id, catalog_id)
select p.id, c.id
from public.profiles p
cross join public.service_catalog c
where p.id in ('00000000-0000-4000-a000-000000000002', '00000000-0000-4000-a000-000000000012')
  and c.service_type in ('emergency', 'routine');

-- Slamet: motor saja. Hendra: mobil saja.
insert into public.partner_services (partner_id, catalog_id)
select '00000000-0000-4000-a000-000000000011', id from public.service_catalog
where service_type in ('emergency', 'routine') and vehicle_type = 'motor';

insert into public.partner_services (partner_id, catalog_id)
select '00000000-0000-4000-a000-000000000013', id from public.service_catalog
where service_type in ('emergency', 'routine') and vehicle_type = 'mobil';

-- Demo Derek: derek motor & mobil.
insert into public.partner_services (partner_id, catalog_id)
select '00000000-0000-4000-a000-000000000003', id from public.service_catalog
where service_type = 'towing';


-- -----------------------------------------------------------------------------
-- 5. Posisi sementara mitra online (dipindah oleh demo_place_near_me)
-- -----------------------------------------------------------------------------
insert into public.partner_presence (partner_id, lat, lng) values
  ('00000000-0000-4000-a000-000000000002', -7.7829, 110.3671),
  ('00000000-0000-4000-a000-000000000003', -7.7956, 110.3895),
  ('00000000-0000-4000-a000-000000000011', -7.7712, 110.3770),
  ('00000000-0000-4000-a000-000000000012', -7.8010, 110.3550),
  ('00000000-0000-4000-a000-000000000013', -7.7880, 110.4010);


-- -----------------------------------------------------------------------------
-- 6. Garasi Demo Pelanggan
-- -----------------------------------------------------------------------------
-- Honda Beat punya jatah servis gratis dealer 4×, terpakai 1, batas 16.000 km
-- (odometer terakhirnya 12.450 km, jadi jatahnya masih berlaku). Dipakai Dealer Resmi.
insert into public.vehicles
  (id, user_id, type, brand, model, plate_number, year, is_primary,
   free_service_total, free_service_used, free_service_max_km)
values
  ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-a000-000000000001',
   'motor', 'Honda', 'Beat', 'AB 1234 XY', 2024, true, 4, 1, 16000),
  ('00000000-0000-4000-b000-000000000002', '00000000-0000-4000-a000-000000000001',
   'mobil', 'Toyota', 'Avanza', 'AB 5678 ZZ', 2019, false, null, 0, null);


-- -----------------------------------------------------------------------------
-- 7. Riwayat order selesai + ulasan (isi layar Pesanan, Pendapatan, rating)
-- -----------------------------------------------------------------------------
-- Foto bukti memakai path contoh (file-nya tidak ada); aplikasi menampilkan
-- gambar pengganti bila foto gagal dimuat.
insert into public.orders
  (customer_id, partner_id, vehicle_id, service_type, package_id, status,
   pickup_lat, pickup_lng, pickup_address, issue_category, issue_description,
   proof_photo_path, odometer_km, distance_km, estimated_price, final_price,
   platform_fee, partner_earning, payment_method, payment_status,
   accepted_at, completed_at, created_at)
select '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000002',
       v.vehicle_id, c.service_type, c.id, 'completed',
       -7.7830, 110.3700, v.alamat, v.kategori, v.keterangan,
       'contoh/bukti.jpg', v.odometer, v.jarak, v.estimasi, v.harga,
       round(v.harga * 0.10), v.harga - round(v.harga * 0.10)::integer, 'cash', 'paid',
       now() - v.lalu, now() - v.lalu + interval '45 minutes', now() - v.lalu - interval '5 minutes'
from (values
  ('Ban bocor (motor)', '00000000-0000-4000-b000-000000000001'::uuid, 'Ban bocor',
   'Ban belakang kempes kena paku', 'Jl. Kaliurang Km 5', null::integer, 1.6, 31000, 31000, interval '20 days'),
  ('Ganti oli (motor)', '00000000-0000-4000-b000-000000000001'::uuid, null,
   'Ganti oli rutin', 'Jl. Kaliurang Km 5', 12450, 2.1, 70000, 70000, interval '12 days'),
  ('Aki soak (mobil)',  '00000000-0000-4000-b000-000000000002'::uuid, 'Aki soak',
   'Mobil tidak mau starter pagi hari', 'Jl. Gejayan No. 10', null, 3.0, 84000, 90000, interval '3 days')
) as v (paket, vehicle_id, kategori, keterangan, alamat, odometer, jarak, estimasi, harga, lalu)
join public.service_catalog c on c.name = v.paket;

-- Ulasan (trigger otomatis memperbarui rating Budi).
insert into public.reviews (order_id, customer_id, partner_id, rating, comment)
select o.id, o.customer_id, o.partner_id, r.rating, r.komentar
from public.orders o
join public.service_catalog c on c.id = o.package_id
join (values
  ('Ban bocor (motor)', 5, 'Cepat datang, ramah, harga sesuai estimasi.'),
  ('Ganti oli (motor)', 5, 'Rapi dan menjelaskan kondisi motor.'),
  ('Aki soak (mobil)',  4, 'Membantu sekali walau harga sedikit di atas estimasi.')
) as r (paket, rating, komentar) on r.paket = c.name
where o.customer_id = '00000000-0000-4000-a000-000000000001';


-- -----------------------------------------------------------------------------
-- 8. Bank soal kuis (40 soal contoh)
-- -----------------------------------------------------------------------------
-- 15 soal dari docs/research/2026-12-17-persyaratan-pendaftaran-mitra.md 6.3,
-- sisanya tambahan. BELUM ditinjau ahli: perlu diperiksa dosen/guru otomotif
-- sebelum dipakai sungguhan. Urutan pilihan diacak saat kuis dimulai.
insert into public.quiz_questions (scope, category, question, options, correct_index)
values
  -- Umum -----------------------------------------------------------------------
  ('umum', 'mesin', 'Fungsi utama busi pada mesin bensin adalah…',
   '["Memercikkan bunga api untuk membakar campuran udara dan bahan bakar", "Mengatur campuran udara dan bahan bakar", "Mengisi ulang aki", "Mendinginkan kepala silinder"]', 0),
  ('umum', 'mesin', 'Elektroda busi tampak hitam, basah, dan berkerak karbon. Penyebab paling umum adalah…',
   '["Campuran bahan bakar terlalu kurus", "Campuran bahan bakar terlalu kaya atau oli ikut terbakar", "Tegangan aki terlalu tinggi", "Tekanan ban kurang"]', 1),
  ('umum', 'mesin', 'Pada oli berkode SAE 10W-40, bagian "10W" menunjukkan…',
   '["Kandungan aditif 10%", "Interval ganti oli 10.000 km", "Tingkat kekentalan oli pada suhu dingin", "Kekentalan pada suhu kerja mesin"]', 2),
  ('umum', 'kelistrikan', 'Komponen yang menaikkan tegangan rendah menjadi tegangan tinggi untuk busi adalah…',
   '["Regulator", "Motor starter", "Sekring", "Koil pengapian"]', 3),
  ('umum', 'kelistrikan', 'Tegangan nominal aki pada mobil penumpang dan kebanyakan sepeda motor adalah…',
   '["12 volt", "6 volt", "24 volt", "220 volt"]', 0),
  ('umum', 'kelistrikan', 'Saat melepas aki, kabel mana yang dilepas lebih dulu?',
   '["Positif (+)", "Negatif (−)", "Keduanya bersamaan", "Bebas, tidak ada bedanya"]', 1),
  ('umum', 'kelistrikan', 'Sekring putus. Penggantinya sebaiknya…',
   '["Sekring dengan ampere lebih besar supaya tidak putus lagi", "Kawat tembaga", "Sekring dengan ampere yang sama, lalu dicari penyebab putusnya", "Disambung langsung tanpa sekring"]', 2),
  ('umum', 'keselamatan', 'Lampu indikator tekanan oli menyala saat mesin hidup. Tindakan yang benar adalah…',
   '["Lanjutkan perjalanan sampai bengkel terdekat", "Tambah putaran mesin agar tekanan naik", "Abaikan bila suara mesin masih normal", "Matikan mesin secepatnya, lalu periksa jumlah dan kebocoran oli"]', 3),
  ('umum', 'keselamatan', 'Mengapa tutup radiator tidak boleh dibuka saat mesin masih panas?',
   '["Cairan pendingin bertekanan dan panas bisa menyembur dan melukai", "Air radiator akan membeku", "Kipas radiator akan mati", "Termostat akan rusak"]', 0),
  ('umum', 'keselamatan', 'Kamu menangani kendaraan mogok di tepi jalan. Yang dilakukan lebih dulu adalah…',
   '["Langsung membuka kap mesin", "Menyalakan lampu hazard dan memasang segitiga pengaman", "Meminta pelanggan mengatur lalu lintas", "Mematikan semua lampu supaya aki hemat"]', 1),
  ('umum', 'keselamatan', 'Sebelum bekerja di bawah kendaraan yang didongkrak, kamu harus…',
   '["Memastikan mesin tetap hidup", "Cukup mengandalkan dongkrak", "Memasang penyangga (jack stand) dan mengganjal roda", "Membuka semua pintu"]', 2),
  -- Motor ----------------------------------------------------------------------
  ('motor', 'mesin', 'Pada motor matic (CVT), komponen yang meneruskan putaran dari puli depan ke puli belakang adalah…',
   '["Rantai keteng", "Kabel gas", "Kampas rem", "V-belt"]', 3),
  ('motor', 'mesin', 'Motor matic bergetar ("gredek") saat mulai berjalan. Yang paling dulu diperiksa adalah…',
   '["Kampas kopling sentrifugal dan mangkok kopling", "Lampu depan", "Saringan bensin", "Kaca spion"]', 0),
  ('motor', 'mesin', 'Rantai roda motor disetel terlalu kencang. Akibatnya…',
   '["Konsumsi bensin turun", "Gir dan rantai lebih cepat aus serta bantalan roda terbebani", "Rem lebih pakem", "Lampu lebih terang"]', 1),
  ('motor', 'mesin', 'Oli gardan pada motor matic berfungsi untuk…',
   '["Mendinginkan V-belt", "Melumasi piston", "Melumasi gigi reduksi akhir di roda belakang", "Menggerakkan rem"]', 2),
  ('motor', 'mesin', 'Motor sulit hidup dan kompresi mesin rendah. Penyebab yang mungkin adalah…',
   '["Tekanan ban kurang", "Kampas rem habis", "Bohlam lampu putus", "Ring piston aus atau klep tidak menutup rapat"]', 3),
  ('motor', 'kelistrikan', 'Tombol starter ditekan, terdengar bunyi "cetek-cetek" dan lampu meredup. Dugaan pertama adalah…',
   '["Aki lemah atau terminal aki kendur", "Bensin habis", "Oli mesin berlebih", "Ban kempis"]', 0),
  ('motor', 'kelistrikan', 'Aki motor masih baru tetapi sering tekor. Bagian yang perlu diperiksa adalah…',
   '["Saringan udara", "Sistem pengisian (spul dan kiprok)", "Kampas kopling", "Rantai roda"]', 1),
  ('motor', 'keselamatan', 'Setelah mengganti kampas rem cakram motor, sebelum motor dipakai kamu harus…',
   '["Melumasi piringan dengan oli", "Mengurangi minyak rem", "Menekan tuas rem berulang sampai terasa keras, lalu mencoba rem pelan-pelan", "Langsung mengembalikannya ke pelanggan"]', 2),
  ('motor', 'keselamatan', 'Setelah memasang kembali roda belakang motor, yang wajib dipastikan adalah…',
   '["Warna velg sama", "Bensin penuh", "Klakson berbunyi", "Mur as roda kencang sesuai spesifikasi dan rem berfungsi"]', 3),
  -- Mobil ----------------------------------------------------------------------
  ('mobil', 'mesin', 'Pedal rem terasa empuk dan harus diinjak dalam. Penyebab umum dan tindakannya adalah…',
   '["Ada udara di saluran rem, jadi dilakukan buang angin (bleeding)", "Ban kempis, jadi dipompa", "Aki lemah, jadi diisi ulang", "Oli mesin kurang, jadi ditambah"]', 0),
  ('mobil', 'mesin', 'Minyak rem DOT 3 atau DOT 4 perlu diganti berkala terutama karena…',
   '["Warnanya berubah", "Menyerap air sehingga titik didihnya turun", "Cepat menguap habis", "Membuat pedal terlalu keras"]', 1),
  ('mobil', 'mesin', 'Suhu mesin naik saat macet dan kipas radiator tidak berputar. Yang diperiksa adalah…',
   '["Kampas kopling", "Tekanan ban", "Motor kipas, relai, sekring, dan sensor suhunya", "Wiper"]', 2),
  ('mobil', 'mesin', 'Putaran mesin naik tetapi laju mobil manual tidak bertambah. Gejala ini menunjukkan…',
   '["Aki soak", "Busi terlalu panas", "Ban terlalu keras", "Kopling selip"]', 3),
  ('mobil', 'mesin', 'Setir bergetar hanya pada kecepatan tinggi. Pemeriksaan pertama yang tepat adalah…',
   '["Keseimbangan roda (balancing) dan kondisi ban", "Kampas kopling", "Saringan kabin", "Koil pengapian"]', 0),
  ('mobil', 'kelistrikan', 'Mobil injeksi brebet dan lampu "Check Engine" menyala. Langkah awal yang paling tepat adalah…',
   '["Langsung mengganti semua busi", "Membaca kode kerusakan dengan alat pemindai OBD", "Menguras tangki bensin", "Mengganti aki"]', 1),
  ('mobil', 'kelistrikan', 'Saat menjumper aki, ujung terakhir kabel hitam sebaiknya dipasang ke…',
   '["Terminal positif aki yang soak", "Terminal positif aki penolong", "Bagian logam mesin mobil mogok yang jauh dari aki", "Bodi mobil penolong yang dicat"]', 2),
  ('mobil', 'keselamatan', 'Tekanan angin ban mobil yang disarankan paling tepat dilihat pada…',
   '["Angka maksimum di dinding ban", "Perkiraan montir", "Ukuran velg", "Stiker pabrikan di pilar pintu atau buku pedoman pemilik"]', 3),
  ('mobil', 'keselamatan', 'Cara mengencangkan mur roda mobil yang benar adalah…',
   '["Menyilang bertahap sampai momen yang disarankan", "Berurutan searah jarum jam sekali kencang", "Cukup dengan tangan", "Hanya dua mur yang dikencangkan penuh"]', 0),
  -- Derek ----------------------------------------------------------------------
  ('derek', 'mesin', 'Mobil penggerak empat roda (AWD/4WD) yang mogok sebaiknya diangkut dengan…',
   '["Diderek dengan roda depan diangkat", "Derek gendong (flatbed) sehingga semua roda terangkat", "Ditarik dengan tali oleh mobil biasa", "Didorong manual"]', 1),
  ('derek', 'mesin', 'Mobil matic penggerak roda depan diderek jauh dengan roda depan tetap menggelinding. Risikonya…',
   '["Aki cepat penuh", "Rem belakang lebih pakem", "Transmisi rusak karena tidak terlumasi", "Tidak ada risiko"]', 2),
  ('derek', 'mesin', 'Sebelum mobil matic ditarik winch ke atas flatbed, posisi yang benar adalah…',
   '["Tuas di P dan rem parkir aktif", "Tuas di D", "Tuas di R", "Tuas di N dan rem parkir dilepas"]', 3),
  ('derek', 'mesin', 'Cara mengikat sepeda motor di atas truk derek yang benar adalah…',
   '["Diikat dari beberapa sisi sampai suspensi sedikit tertekan dan motor tegak", "Cukup memakai standar samping", "Diikat pada kaca spion", "Ditidurkan supaya tidak jatuh"]', 0),
  ('derek', 'kelistrikan', 'Mobil dengan rem parkir elektrik mogok karena aki habis. Supaya bisa dipindahkan…',
   '["Ditarik paksa sampai roda berputar", "Beri daya sementara (jumper) lalu lepaskan rem sesuai buku pedoman", "Kabel rem dipotong", "Ban dikempiskan"]', 1),
  ('derek', 'kelistrikan', 'Kamu diminta mengangkut mobil listrik atau hybrid yang mogok. Langkah yang benar adalah…',
   '["Membuka baterai tegangan tinggi", "Menderek dengan roda penggerak menggelinding", "Mengikuti panduan darurat pabrikan dan memakai flatbed", "Menyiram baterai dengan air"]', 2),
  ('derek', 'keselamatan', 'Berat kendaraan melebihi kapasitas truk derekmu. Tindakan yang benar adalah…',
   '["Tetap diangkut asal pelan", "Mengurangi angin ban truk", "Meminta pelanggan duduk di kabin mobilnya", "Menolak dan menyarankan truk dengan kapasitas yang cukup"]', 3),
  ('derek', 'keselamatan', 'Sling baja terlihat ada kawat yang putus. Kamu sebaiknya…',
   '["Tidak memakainya dan menggantinya", "Memakainya untuk kendaraan ringan saja", "Melilitnya dengan lakban", "Melumasinya lalu dipakai lagi"]', 0),
  ('derek', 'keselamatan', 'Saat winch menarik kendaraan, orang di sekitar harus…',
   '["Memegang kabel supaya lurus", "Menjauh dari garis tarikan kabel", "Berdiri di antara truk dan kendaraan", "Duduk di atas kap mesin"]', 1),
  ('derek', 'keselamatan', 'Setelah mobil berada di atas flatbed dan sebelum truk berjalan, yang wajib dilakukan adalah…',
   '["Membuka jendela mobil", "Menyalakan mesin mobil", "Mengikat roda dengan benar dan memeriksa ulang ikatannya", "Melepas aki mobil"]', 2),
  ('derek', 'keselamatan', 'Menaikkan mobil di bahu jalan pada malam hari. Perlengkapan yang wajib dipakai adalah…',
   '["Senter ponsel saja", "Payung", "Tidak perlu apa-apa bila cepat", "Lampu rotator, segitiga pengaman, dan rompi reflektif"]', 3)
on conflict (question) do nothing;


-- -----------------------------------------------------------------------------
-- 9. Contoh pengajuan mitra (Dedi Kurniawan) yang menunggu verifikasi
-- -----------------------------------------------------------------------------
-- Path "contoh/…" tidak punya file; aplikasi menampilkan gambar pengganti.
-- Akun ini ditandai is_demo supaya pendaftarannya bisa diulang saat demo.
update public.profiles set is_demo = true
where id = '00000000-0000-4000-a000-000000000005';

insert into public.partner_applications
  (user_id, nik_last4, consent_version, consent_at, specialization, experience_years, photo_code,
   tools, quiz_passed, submitted_at)
select id, '1234', 'v1.0', now() - interval '3 hours', '{motor}', 3, 'MG-7K42',
       '{kunci_ring_pas,obeng,kunci_busi,tang,pompa}', true, now() - interval '2 hours'
from public.profiles
where id = '00000000-0000-4000-a000-000000000005' and verification_status = 'pending_verification'
on conflict (user_id) do nothing;

insert into public.partner_documents (application_id, doc_type, slot, storage_path)
select a.id, d.doc_type, d.slot, 'contoh/' || d.doc_type || '-' || d.slot || '.jpg'
from public.partner_applications a
cross join public.required_documents('montir') d
where a.user_id = '00000000-0000-4000-a000-000000000005' and a.photo_code = 'MG-7K42'
on conflict do nothing;

insert into public.quiz_attempts
  (user_id, question_ids, option_order, answers, score, total, category_scores, passed, started_at, finished_at)
select a.user_id, '{}', '{}', '{}', 13, 15, '{"mesin": 5, "kelistrikan": 4, "keselamatan": 4}', true,
       now() - interval '150 minutes', now() - interval '135 minutes'
from public.partner_applications a
where a.user_id = '00000000-0000-4000-a000-000000000005' and a.photo_code = 'MG-7K42'
  and not exists (select 1 from public.quiz_attempts q where q.user_id = a.user_id);


-- -----------------------------------------------------------------------------
-- 10. Dealer resmi contoh (nama pelesetan, bukan dealer sungguhan)
-- -----------------------------------------------------------------------------
-- Koordinat sementara di Yogyakarta; dipindah oleh demo_place_near_me.
insert into public.dealers
  (id, name, brand, vehicle_type, address, lat, lng, rating,
   offers_home_service, home_service_fee, regular_price, est_parts_price, slot_capacity)
values
  ('00000000-0000-4000-c000-000000000001', 'AHAZZ Sinar Jaya Motor', 'Honda', 'motor',
   'Jl. Kaliurang Km 6, Sleman', -7.7560, 110.3790, 4.8, true, 25000, 75000, 45000, 2),
  ('00000000-0000-4000-c000-000000000002', 'AHAZZ Kaliurang', 'Honda', 'motor',
   'Jl. Kaliurang Km 9, Sleman', -7.7330, 110.3860, 4.6, false, 0, 70000, 45000, 1),
  ('00000000-0000-4000-c000-000000000003', 'Hondo Motor Magelang', 'Honda', 'motor',
   'Jl. Magelang Km 5, Sleman', -7.7610, 110.3610, 4.7, true, 30000, 80000, 50000, 2),
  ('00000000-0000-4000-c000-000000000004', 'Yamaho Mitra Gejayan', 'Yamaha', 'motor',
   'Jl. Gejayan No. 21, Sleman', -7.7740, 110.3900, 4.7, true, 25000, 75000, 50000, 2),
  ('00000000-0000-4000-c000-000000000005', 'Toyoto Ringroad Utara', 'Toyota', 'mobil',
   'Jl. Ringroad Utara No. 88, Sleman', -7.7590, 110.4000, 4.7, true, 75000, 350000, 425000, 2),
  ('00000000-0000-4000-c000-000000000006', 'Hondo Mobil Janti', 'Honda', 'mobil',
   'Jl. Janti No. 12, Bantul', -7.8010, 110.4080, 4.5, false, 0, 375000, 450000, 2)
on conflict (id) do nothing;

commit;
