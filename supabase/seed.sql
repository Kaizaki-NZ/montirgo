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
-- Honda Beat punya jatah servis gratis dealer 4×, terpakai 1, batas 4.000 km
-- (dipakai fitur Dealer Resmi di Lapis 3).
insert into public.vehicles
  (id, user_id, type, brand, model, plate_number, year, is_primary,
   free_service_total, free_service_used, free_service_max_km)
values
  ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-a000-000000000001',
   'motor', 'Honda', 'Beat', 'AB 1234 XY', 2024, true, 4, 1, 4000),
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

commit;
