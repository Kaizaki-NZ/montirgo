# MontirGo — Dokumen Desain Teknis (v1, draf untuk disetujui)

Tanggal: 17 Desember 2026
Dasar: spesifikasi awal proyek & catatan kerja (pribadi, tidak di repo),
[`design-system/montirgo/MASTER.md`](../design-system/montirgo/MASTER.md),
[`research/2026-12-17-persyaratan-pendaftaran-mitra.md`](research/2026-12-17-persyaratan-pendaftaran-mitra.md).

Dokumen ini menjawab tiga hal: **alur aplikasi per peran**, **skema database final**, dan **urutan milestone**.
Setelah disetujui, langkah berikutnya adalah rencana implementasi per tugas (skill `writing-plans`).

---

## 0. Prinsip yang mengikat semua keputusan

1. **Siap demo live di 2 HP (Januari 2027, bila lolos penilaian dosen) adalah target nomor satu.** Lapis 1 harus stabil dulu sebelum menyentuh Lapis 2.
2. **Kode bisa dijelaskan ke dosen.** Satu pola saja: `Screen → Provider → Service → Supabase`. Tanpa code generation
   (tanpa freezed/json_serializable/riverpod), tanpa router package. Model ditulis tangan dengan `fromMap`/`toMap`.
3. **Aturan penting ditegakkan di database** (RLS, trigger, fungsi RPC), bukan hanya disembunyikan di UI.
4. **100% free tier.** Tidak ada Edge Function berbayar, tidak ada API KYC, tidak ada Midtrans, tidak ada FCM.

---

## 1. Arsitektur aplikasi

### 1.1 Struktur folder

```
lib/
  main.dart                  # init Supabase, notifikasi, MultiProvider, MaterialApp
  core/
    env.dart                 # SUPABASE_URL & ANON_KEY (lewat --dart-define, bukan hardcode)
    theme.dart               # ThemeData light/dark dari token DESIGN.md (frontmatter)
    constants.dart           # kShowDemoLogin (tombol Demo di Masuk), kShowDemoTools (tombol simulasi
                             # perjalanan & status dealer), radius pencarian, tarif, dll.
    format.dart              # formatRupiah(), formatJarak(), formatMenit()
    geo.dart                 # haversineKm()
  models/                    # Profile, Vehicle, Order, Review, Message, ServicePackage, ...
  services/                  # satu kelas per tabel/fitur, isinya query Supabase saja
    auth_service.dart
    profile_service.dart
    order_service.dart
    location_service.dart    # geolocator + geocoding
    tracking_service.dart    # partner_locations (kirim & dengar)
    storage_service.dart     # upload foto (kompres dulu)
    notification_service.dart
    ...
  providers/                 # ChangeNotifier, pegang state & panggil service
    auth_provider.dart
    order_provider.dart      # order aktif pelanggan + stream realtime
    partner_provider.dart    # status online, order masuk, order aktif mitra
    ...
  screens/
    auth/ onboarding/ customer/ partner/ partner_signup/ admin/ shared/
  widgets/                   # tombol utama, kartu status, skeleton, banner offline, dll.
```

### 1.2 Navigasi & role routing

- Tanpa `go_router`. Satu widget `AuthGate` di `home:` `MaterialApp` yang mendengarkan `AuthProvider`:

```
belum lihat onboarding (SharedPreferences)  → OnboardingScreen
belum login                                 → LoginScreen
login, profile.role == customer             → CustomerShell (Beranda · Pesanan · Garasi · Akun)
login, role == partner, verification ≠ verified → PartnerSignupFlow / StatusPengajuan / BerandaMitraTerkunci
login, role == partner, verified            → PartnerShell (Beranda · Order · Pendapatan · Akun)
login, role == admin                        → AdminScreen (daftar verifikasi)
```

- Pindah layar di dalam alur memakai `Navigator.push` biasa. Notifikasi lokal membawa `payload = order_id`,
  saat diketuk membuka layar tracking/order aktif.

### 1.3 Realtime

Satu pola: provider berlangganan `supabase.from('orders').stream(primaryKey: ['id']).eq('id', orderId)` (atau
channel `postgres_changes`), lalu `notifyListeners()`. Saat status berubah, provider memanggil
`NotificationService.show()` + `HapticFeedback.mediumImpact()`.

Tabel yang perlu ditambahkan ke publikasi `supabase_realtime`: `orders`, `partner_locations`, `messages`.
Realtime menghormati RLS, jadi mitra hanya menerima order yang memang boleh ia lihat.

---

## 2. Alur per peran

### 2.1 Pelanggan — alur Darurat (Lapis 1, inti demo)

```
Beranda (peta + DraggableScrollableSheet, lokasi GPS otomatis)
  └─ "Panggil Montir Darurat"
      → Form: kendaraan (dari Garasi atau isi cepat), kendala (chip), foto kerusakan (opsional), catatan
      → Estimasi biaya tampil (dari service_catalog + biaya jarak)           [layar 4]
      → "Cari Montir Terdekat" → INSERT orders(status='searching')            [layar 23]
           ├─ ada mitra menerima (realtime)  → Lacak Montir                   [layar 5]
           └─ 3 menit tanpa mitra / pelanggan batal → status 'cancelled',
              cancel_reason='no_partner' / 'customer'                         [layar 24 / 25]
      → Lacak: posisi mitra live di peta, status: Diterima → Menuju Lokasi → Dikerjakan
      → Selesai: lihat foto bukti, harga final, status bayar → Rating & ulasan [layar 6]
      (Tunai/Digital dipilih saat memesan; di layar 6 hanya kekurangan dana digital yang dibayar)
```

- **Batal**: pelanggan boleh batal saat `searching`/`accepted`/`on_the_way` (dialog konfirmasi, wajib alasan).
  Setelah `in_progress` tombol batal disembunyikan dan RLS menolaknya.
- **Timeout pencarian 3 menit** dihitung di klien (sederhana, cukup untuk demo); kolom `search_expires_at` disimpan
  supaya mitra tidak melihat order kedaluwarsa. Nilainya diisi saat insert sesuai jenis layanan:
  `emergency`/`towing` = `now() + 3 menit`, `routine` = `now() + 2 jam` (mitra pilihan butuh waktu membuka aplikasi).
- **Mitra membatalkan order Darurat/Derek** (sebelum `in_progress`): order kembali `searching`, `partner_id = null`, dan
  `search_expires_at` disetel ulang ke `now() + 3 menit` supaya mitra lain bisa melihatnya lagi.

### 2.2 Mitra — mode kerja (Lapis 1)

```
Beranda Mitra: toggle "Siap Terima Order" (trigger DB menolak bila belum verified)
  └─ online → aplikasi upsert posisi ke partner_presence tiap 30 detik (tabel privat, lihat 3.2)
     → dengar order 'searching' (realtime) → filter di klien: jarak ≤ service_radius_km (Haversine),
       jenis kendaraan & layanan termasuk partner_services
     → Kartu order masuk: jenis layanan, jarak, estimasi pendapatan, Terima/Tolak + hitung mundur 30 detik
     → Terima = RPC accept_order(order_id)  (atomik, yang pertama menang)
         ├─ berhasil → Order Aktif                                            [layar 9]
         ├─ ditolak database (sudah diambil) → SnackBar "Order sudah diambil mitra lain", kartu hilang
         └─ internet putus → SnackBar, kartu tetap ada dengan 30 detik baru
     → selama menangani Darurat/Derek tidak ditawari order lain (satu order langsung per mitra)
     → izin lokasi/GPS belum siap → kartu "Izin lokasi belum ada" + tombol; order belum ditampilkan
  Order Aktif: satu tombol besar yang labelnya berganti:
     "Berangkat"  → on_the_way   (mulai kirim partner_locations tiap 5 detik)
     "Sudah Sampai, Mulai Kerjakan" → in_progress
     "Selesai" → wajib foto bukti + harga final → completed
  Tombol "Simulasi Perjalanan" (hanya saat on_the_way, dikontrol kShowDemoTools):
     menggerakkan titik dari posisi mitra ke pelanggan dalam ±30 langkah, 1 detik per langkah.
Pendapatan: total & daftar order completed (hari ini / minggu ini).
```

### 2.3 Pendaftaran mitra & admin (Lapis 2)

Mengikuti riset bagian 6.2, disederhanakan untuk MVP:

```
Daftar (pilih peran Mitra + tipe montir/bengkel/towing)   → verification_status = 'draft'
  → Langkah 2 Dokumen (KTP, selfie-KTP, SIM/STNK/KIR sesuai tipe, checkbox PDP)
  → Langkah 3 Bukti keahlian (foto kerja dengan kode unik, toolkit / foto bengkel / foto truk)
  → Langkah 4 Kuis: RPC start_quiz() → 15 soal tanpa kunci; RPC submit_quiz(answers) → skor
  → RPC submit_application() → 'pending_verification'      → Status Pengajuan [34]
Admin: daftar pengajuan → detail (foto diunduh dengan sesi admin, skor kuis)
  → Setujui ('verified', is_probation = true) / Minta Revisi ('needs_revision' + catatan) / Tolak ('rejected' + alasan, dokumen dihapus)
```

**Masa percobaan** (angka desain sendiri, sesuai riset): mitra baru disetujui dengan `is_probation = true`. Selama itu
hanya boleh menerima layanan `is_light = true` dan maksimal 3 order/hari (dicek `accept_order`). Trigger `on_review_insert`
menambah `probation_jobs_done`; bila sudah **≥ 10 order selesai** dan `rating_avg ≥ 4,0`, `is_probation` otomatis jadi
`false`. Bila 30 hari sejak disetujui belum memenuhi, admin meninjau manual (tidak diotomatiskan untuk MVP).

Untuk demo: akun **Demo Mitra** sudah `verified` dan tidak dalam masa percobaan, dan satu akun contoh sengaja `pending_verification`
supaya layar admin punya isi.

### 2.4 Turunan Lapis 2: Servis Berkala, Derek, eskalasi, chat

- **Pintu Servis Berkala** = layar 45 Pilih Cara Servis: "Montir & Bengkel MontirGo" (alur di bawah) atau
  "Dealer Resmi" (2.5). Istilah di UI selalu "Servis Berkala"; di DB tetap `service_type='routine'`.
- **Servis Berkala via mitra** = order `service_type='routine'` + `package_id` + `scheduled_at` + pelanggan memilih mitra
  (layar 40 → 14 Pilih Mitra, urut jarak & rating; data dari RPC `nearby_partners`, yang hanya mengembalikan jarak,
  bukan koordinat mitra). Order langsung berisi `partner_id`, status `searching` →
  mitra yang dipilih menerima/menolak dalam 2 jam (`search_expires_at`). Bila ditolak, dibatalkan mitra, atau
  kedaluwarsa, order menjadi `cancelled` (`cancel_reason = 'partner_declined'` / `'no_partner'`) dan pelanggan
  memilih mitra lain dengan order baru. Order `routine` **tidak pernah** kembali ke `partner_id = null`, jadi tidak
  pernah terlihat oleh mitra lain.
- **Derek** = `service_type='towing'` + titik tujuan (dropoff). Estimasi = tarif dasar + `per_km × jarak(pickup, dropoff)`.
  Hanya mitra `partner_type='towing'` yang melihatnya.
- **Eskalasi montir → derek**: mitra di Order Aktif menekan "Butuh Derek" (layar 19) → `orders.needs_towing = true`
  → pelanggan melihat layar 28 Konfirmasi Derek → bila setuju, order montir diselesaikan dan
  pelanggan membuat order towing baru dengan `escalated_from_order_id`. Pelanggan tetap pembuat order, jadi RLS-nya sama.
  - Keadaannya dibaca dari `needs_towing` + `towing_answered_at`: perlu & belum dijawab = menunggu, perlu & dijawab =
    disetujui, tidak perlu & dijawab = ditolak. RPC: `request_towing` (mitra, wajib alasan & titik tujuan) dan
    `respond_towing` (pelanggan setuju/menolak; mitra hanya bisa menarik sarannya). Selama menunggu, order tidak bisa
    ditutup.
  - Setelah setuju, pelanggan langsung ke Pesan Derek (tujuan terisi dari saran montir) tanpa menunggu montir menutup
    ordernya. Bila ia keluar dulu, tombol Pesan Derek tetap ada di layar Lacak dan Pembayaran & Ulasan order montir.
  - Dana digital order montir: biaya cek diambil dari dana yang ditahan, sisanya kembali. Derek dibayar terpisah.
  - Order montir ditutup oleh **mitra** lewat `update_order_status(..., 'completed')` seperti biasa. Bila
    `needs_towing = true`: `final_price` diisi otomatis **biaya diagnosa** (tetap, Rp25.000 + biaya jarak; angka desain
    sendiri, ditampilkan di layar 28 sebelum pelanggan setuju), dan **foto bukti tetap wajib** (foto kondisi kendaraan
    sebagai dasar keputusan derek). Potongan 10% berlaku seperti order lain.
  - Bila pelanggan menolak derek, `needs_towing` kembali `false` dan mitra melanjutkan atau menutup order seperti biasa.
- **Chat** = tabel `messages` per order, realtime, hanya dua pihak order yang bisa baca/tulis.
  - Dibuka sejak mitra menerima (`accepted`) sampai order selesai; setelah itu hanya bisa dibaca.
  - Tabel hanya bisa dibaca klien. Menulis lewat RPC `send_message` (id dibuat aplikasi, jadi kirim ulang tidak
    menggandakan pesan) dan `mark_messages_read`.
  - `messages.partner_id` = mitra saat pesan dikirim. Bila mitra membatalkan dan order diambil mitra lain, mitra baru
    tidak membaca percakapan lama.
  - Foto disimpan di `order-photos/{order_id}/chat-{id}.jpg`.

### 2.5 Servis di Dealer Resmi (Lapis 3, simulasi)

Tujuan: pengguna kendaraan baru bisa memakai jatah servis gratis dari dealer, atau servis berbayar di dealer,
dari MontirGo, tanpa membuka aplikasi tiap merek. **Ini simulasi**: tidak ada koneksi ke sistem dealer sungguhan,
tidak ada akun petugas dealer, dan nama dealer adalah pelesetan (AHAZZ, Hondo, dll.) tanpa logo/warna merek asli.

```
Servis Berkala (45) → "Dealer Resmi"
  → Pilih Dealer (42): hanya dealer yang merek & jenis kendaraannya cocok, urut jarak;
                       filter Semua / Datang ke Dealer / Servis ke Rumah; jatah gratis tampil di atas
  → Booking Dealer (43): Datang ke Dealer / Servis ke Rumah (+biaya kunjungan dealer),
                       paket (Servis Berkala ke-N Gratis Jasa bila ada jatah, atau Reguler), tanggal & jam, catatan
  → "Booking Sekarang" = RPC create_dealer_booking() → status langsung 'confirmed' + kode booking
  → Booking Terkonfirmasi (44): kode & QR, jadwal, alamat + Buka Peta, timeline status
       Ubah Jadwal (kembali ke 43 dengan isian) · Batalkan Booking (konfirmasi + alasan) · Lihat Pesanan
```

- **Konfirmasi disimulasikan**: booking langsung `confirmed` (tidak ada pihak dealer yang menyetujui).
  Status berikutnya (`vehicle_received → in_progress → completed`) dimajukan dengan tombol
  **"Simulasi: lanjutkan status"** di layar 44, hanya tampil bila `kShowDemoTools = true`.
- **Slot jam**: tiap dealer punya jam buka tetap (08.00–16.00 WIB, per jam, slot terakhir 15.00) dan kapasitas `slot_capacity` (mis. 2).
  Slot dianggap **Penuh** bila jumlah booking aktif di dealer & jam itu ≥ kapasitas (dihitung oleh RPC `dealer_slots()`).
- **Jatah servis gratis** melekat ke kendaraan: diisi opsional di Tambah Kendaraan (39) lewat switch
  "Kendaraan baru dengan servis gratis dari dealer" → total jatah & batas km. Saat booking `completed` dengan paket
  gratis, `free_service_used` bertambah 1. Bila jatah habis / tidak diisi, hanya paket Reguler yang tampil.
  **Batas km dicek**: jatah tidak berlaku bila odometer servis terakhir (order atau booking dealer selesai) sudah melewati
  `free_service_max_km`; tepat di batas masih boleh. Aplikasi menjelaskan alasannya, dan `create_dealer_booking` menolaknya.
- **Biaya**: jasa Rp0 untuk paket gratis; suku cadang hanya **estimasi** dan "dibayar di dealer"; servis ke rumah
  menambah `home_service_fee` dealer. Tidak ada pembayaran di aplikasi untuk booking dealer, jadi **tidak kena potongan 10%**.
- **Pesanan (16)** menampilkan order mitra dan booking dealer dalam satu daftar (urut tanggal), dengan tag "Dealer Resmi"
  dan status dari tabel ALUR.md bagian 5. Booking `completed` juga memperbarui `maintenance_reminders`
  dengan km yang "dicatat petugas dealer"; dalam simulasi diisi lewat dialog kecil saat menekan tombol simulasi
  ke `completed` (pelanggan biasa tidak pernah diminta mengisi km).

---

## 3. Skema database final

Konvensi: enum Postgres untuk nilai tetap, `uuid` default `gen_random_uuid()`, `timestamptz default now()`.

### 3.1 Enum

```sql
create type user_role            as enum ('customer','partner','admin');
create type partner_type         as enum ('montir','bengkel','towing');
create type verification_status  as enum ('draft','pending_verification','needs_revision','verified','rejected','suspended');
create type vehicle_type         as enum ('motor','mobil');
create type service_type         as enum ('emergency','routine','towing');
create type order_status         as enum ('searching','accepted','on_the_way','in_progress','completed','cancelled');
create type payment_method       as enum ('cash','digital');
create type payment_status       as enum ('unpaid','held','paid','refunded');
create type dealer_booking_status as enum ('confirmed','vehicle_received','in_progress','completed','cancelled');
create type dealer_service_mode  as enum ('at_dealer','home_visit');
```

Keputusan: `pending` di rancangan awal **diganti** `searching` supaya sama dengan teks UI "Mencari Montir".

### 3.2 Tabel inti (Lapis 1)

| Tabel | Kolom penting | Catatan |
|---|---|---|
| `profiles` | `id` (FK auth.users), `full_name`, `phone`, `role`, `partner_type`, `avatar_url`, `is_online`, `is_demo` (akun & mitra contoh), `rating_avg`, `rating_count`, `verification_status`, `is_probation`, `created_at` | Dibuat otomatis oleh trigger `handle_new_user` dari `raw_user_meta_data` (nama, role, partner_type). **Sumber tunggal status verifikasi.** |
| `vehicles` | `id`, `user_id`, `type`, `brand`, `model`, `plate_number`, `year`, `is_primary`, `free_service_total`, `free_service_used`, `free_service_max_km` | Garasi; `Dismissible` + Urungkan. Kolom `free_service_*` opsional (jatah servis gratis dealer, 2.5) |
| `service_catalog` | `id`, `service_type`, `vehicle_type`, `name`, `base_price`, `price_per_km`, `description`, `is_light`, `interval_km` | Dasar estimasi. `is_light` = boleh dikerjakan mitra probation. `interval_km` dipakai pengingat servis |
| `orders` | `id`, `customer_id`, `partner_id`, `vehicle_id`, `service_type`, `package_id`, `status`, `pickup_lat/lng/address`, `dropoff_lat/lng/address`, `issue_category`, `issue_description`, `issue_photo_path`, `proof_photo_path`, `odometer_km`, `distance_km`, `estimated_price`, `final_price`, `platform_fee`, `partner_earning`, `payment_method`, `payment_status`, `held_amount`, `scheduled_at`, `search_expires_at`, `cancel_reason`, `cancelled_by`, `needs_towing`, `escalated_from_order_id`, `accepted_at`, `completed_at`, `created_at`, `updated_at` | Satu tabel untuk tiga jenis layanan |
| `partner_services` | `partner_id`, `catalog_id` (PK gabungan) | Layanan yang dikerjakan mitra (layar 41). Ditambah `profiles.service_radius_km` (default 10, 3–20) dan `profiles.vehicle_types vehicle_type[]` |
| `partner_presence` | `partner_id` (PK, FK profiles), `lat`, `lng`, `updated_at` | Posisi terakhir mitra online, di-*upsert* tiap 30 detik. **Privat**: hanya mitra itu sendiri dan admin yang bisa membaca. Pelanggan hanya menerima jarak lewat RPC `nearby_partners` (UU PDP: data minimal) |
| `partner_locations` | `order_id` (PK), `partner_id`, `lat`, `lng`, `heading`, `updated_at` | Satu baris per order aktif, di-*upsert*. Dihapus saat order selesai. Hanya di sini pelanggan melihat posisi mitra, dan hanya mitra yang sedang menangani ordernya |
| `reviews` | `id`, `order_id` (unique), `customer_id`, `partner_id`, `rating` 1–5, `comment`, `created_at` | Trigger memperbarui `profiles.rating_avg/count` |

### 3.3 Tabel Lapis 2–3

| Tabel | Kolom penting |
|---|---|
| `messages` | `id`, `order_id`, `partner_id` (mitra saat itu), `sender_id`, `body` (≤ 500), `photo_path`, `created_at`, `read_at` |
| `partner_applications` | `user_id` (unique), `nik_last4`, `specialization text[]`, `experience_years`, `service_area`, `business_name/address/lat/lng`, `tow_type`, `tow_capacity_kg`, `nib_number`, `quiz_passed`, `consent_version`, `consent_at`, `reviewer_id`, `review_note`, `reviewed_at`, `submitted_at`, `probation_jobs_done` |
| `partner_documents` | `id`, `application_id`, `doc_type`, `storage_path`, `is_verified`, `expires_on` |
| `quiz_questions` | `id`, `category`, `question`, `options jsonb`, `correct_index`, `active` — **tanpa policy SELECT untuk klien** |
| `quiz_attempts` | `id`, `user_id`, `question_ids int[]`, `answers int[]`, `score`, `total`, `passed`, `started_at`, `finished_at` |
| `favorites` | `customer_id`, `partner_id` (PK gabungan), `created_at`. Hanya penanda langganan; tidak memengaruhi pencarian Darurat/Derek |
| `saved_addresses` | `id`, `user_id`, `label` (≤ 30), `address` (≤ 200, boleh kosong), `lat`, `lng`, `created_at`. Paling banyak 10 per pengguna (trigger). Pilihan cepat di layar Pilih Lokasi |
| `emergency_contacts` | `id`, `user_id`, `name` (≤ 40), `phone` (diawali 08 / +628), `created_at`. Paling banyak 3 per pengguna (trigger). Dipakai tombol SOS |
| `maintenance_reminders` | `id`, `vehicle_id`, `catalog_id` (unik per kendaraan), `last_service_km`, `last_service_date` (boleh kosong), `is_manual` (diisi pelanggan) — target km = `last_service_km + interval_km`, dihitung di Dart |
| `dealers` | `id`, `name` (pelesetan), `brand` (merek kendaraan yang dilayani, mis. 'Honda'), `vehicle_type`, `address`, `lat`, `lng`, `rating`, `offers_home_service`, `home_service_fee`, `regular_price`, `est_parts_price`, `open_hour` (8), `close_hour` (16, jadi slot terakhir 15.00), `slot_capacity` (2) — **hanya data seed, read-only** |
| `dealer_bookings` | `id`, `booking_code` (unique, mis. `DLR-2612-0457`), `customer_id`, `vehicle_id`, `dealer_id`, `mode`, `is_free_service`, `free_service_number`, `scheduled_at`, `notes`, `service_fee`, `home_service_fee`, `est_parts_price`, `status`, `cancel_reason`, `odometer_km`, `visit_lat`, `visit_lng`, `visit_address` (tiga terakhir hanya untuk servis ke rumah), `created_at`, `updated_at`. Satu kendaraan hanya boleh punya satu booking berjalan (indeks unik parsial) |

Booking dealer **tidak** dimasukkan ke tabel `orders`: tidak ada mitra, tidak ada pelacakan, tidak ada pembayaran di
aplikasi, dan statusnya berbeda. Tabel terpisah membuat RLS dan penjelasan ke dosen lebih sederhana.

Perbedaan dari riset: status verifikasi **tidak** disimpan di `partner_applications`, cukup di `profiles`
(satu sumber, dan RLS order cukup mengecek `profiles`).

### 3.4 Fungsi & trigger

| Nama | Jenis | Isi |
|---|---|---|
| `is_admin()` | fungsi `security definer` | `role = 'admin'` untuk `auth.uid()` |
| `is_verified_partner()` | fungsi `security definer` | mitra dengan `verification_status = 'verified'` |
| `handle_new_user()` | trigger `after insert on auth.users` | buat baris `profiles`; role `admin` **tidak bisa** dipilih dari metadata (dipaksa `customer` bila bukan customer/partner) |
| `guard_profile_update()` | trigger `before update on profiles` | tolak `is_online = true` bila belum verified; klien tidak boleh mengubah `role`, `verification_status`, `is_probation`, `rating_*` (kecuali admin) |
| `accept_order(order_id)` | RPC `security definer` | `update orders set partner_id = auth.uid(), status = 'accepted', accepted_at = now() where id = $1 and status = 'searching' and (partner_id is null or partner_id = auth.uid()) and search_expires_at > now() returning *` — cek verified, tipe mitra cocok, batas 3 order/hari saat probation, dan satu order langsung (Darurat/Derek) pada satu waktu |
| `request_towing(order_id, reason, lat, lng, address)` | RPC | mitra menyarankan derek saat `in_progress` (bukan order derek) |
| `respond_towing(order_id, agree)` | RPC | pelanggan setuju/menolak saran derek; mitra hanya bisa menariknya (`agree = false`) |
| `update_order_status(order_id, new_status, ...)` | RPC | hanya transisi sah: `accepted→on_the_way→in_progress→completed`; `completed` wajib `proof_photo_path` & `final_price` (bila `needs_towing = true`, `final_price` dipaksa biaya diagnosa, lihat 2.4). Harga final < Rp100 juta, odometer 0–2.000.000 km |
| `cancel_order(order_id, reason)` | RPC | pelanggan sebelum `in_progress` → `cancelled`. Mitra sebelum `in_progress`, wajib alasan: order `emergency`/`towing` kembali `searching`, `partner_id = null`, `search_expires_at = now() + 3 menit`; order `routine` langsung `cancelled` (`partner_declined`). Juga dipakai mitra pilihan untuk **menolak** order `routine` yang masih `searching` |
| `pay_order(order_id, method)` | RPC | simulasi pelunasan order `completed` milik pemanggil yang belum lunas: kekurangan dana digital, atau order lama tanpa metode |
| `nearby_partners(lat, lng, vehicle_type, catalog_id?)` | RPC `security definer` | mitra verified & online dalam `service_radius_km`-nya, dengan `id`, nama, avatar, rating, `distance_km` (Haversine × 1,3, dibulatkan 0,1 km). Mitra yang posisinya lebih lama dari 15 menit (aplikasi ditutup) tidak ikut, kecuali mitra contoh. **Tidak mengembalikan koordinat.** Dipakai layar 14 Pilih Mitra |
| `demo_place_near_me(lat, lng)` | RPC `security definer` (alat demo) | hanya untuk pemanggil `profiles.is_demo = true`; memindahkan `partner_presence` mitra `is_demo` dan koordinat `dealers` ke sebaran acak 0,5–3 km dari titik itu |
| `on_review_insert()` | trigger | hitung ulang `rating_avg`, `rating_count`; tambah `probation_jobs_done`; bila mitra probation sudah ≥ 10 order dan `rating_avg ≥ 4,0` → `is_probation = false` (2.3) |
| `start_quiz()` / `submit_quiz(answers)` | RPC | ambil 15 soal acak tanpa kunci; nilai di server, maks 3 percobaan, jeda 24 jam |
| `submit_application()` | RPC | cek dokumen wajib + `quiz_passed` → `pending_verification` |
| `review_application(user_id, decision, note)` | RPC admin | ubah status, catat reviewer |
| `nearby_dealers(vehicle_id, lat, lng)` | RPC | dealer yang merek & jenis kendaraannya cocok, urut jarak, dengan `distance_km` dan `next_slot` |
| `dealer_slots(dealer_id, date)` | RPC | daftar jam `open_hour..close_hour-1` + `is_full` (booking aktif di jam itu ≥ `slot_capacity`) |
| `create_dealer_booking(dealer_id, vehicle_id, mode, is_free_service, scheduled_at, notes, visit_lat, visit_lng, visit_address)` | RPC | minimal 1 jam dan maksimal 14 hari ke depan; cek kendaraan milik pemanggil, merek cocok, slot belum penuh, jatah gratis masih ada; hitung biaya; buat `booking_code`; status `confirmed` |
| `advance_dealer_booking(booking_id, odometer_km?)` | RPC simulasi | majukan status satu langkah; saat `completed` dengan paket gratis → `free_service_used + 1`; `odometer_km` wajib. Trigger mencatat semua paket berkala kendaraan itu ke `maintenance_reminders` |
| `set_last_service(vehicle_id, km, date?, catalog_id?)` | RPC | pelanggan mengisi km servis terakhir di luar MontirGo; `km` null = hapus, `catalog_id` null = semua paket. Tidak menimpa catatan dari servis selesai |
| `set_favorite(partner_id, favorite)` | RPC | pelanggan menyimpan/melepas mitra favorit; hanya mitra terverifikasi yang bisa disimpan |
| `my_favorites()` | RPC | mitra favorit pemanggil: nama, tipe, rating, `is_available` (online & terverifikasi). Tanpa nomor HP dan lokasi |
| `reschedule_dealer_booking(booking_id, scheduled_at)` / `cancel_dealer_booking(booking_id, reason)` | RPC | hanya pemilik, hanya saat `confirmed` |

Semua perubahan status order **lewat RPC**, bukan `update` langsung dari klien. Ini membuat aturan transisi
mudah dijelaskan ("lihat fungsi ini") dan aman dari klien yang dimodifikasi.

### 3.5 RLS (ringkas)

| Tabel | Pelanggan | Mitra | Admin |
|---|---|---|---|
| `profiles` | baca diri sendiri + profil mitra yang terkait ordernya / mitra verified (untuk Pilih Mitra) | baca diri + profil pelanggan order miliknya | semua |
| `vehicles` | CRUD miliknya | baca kendaraan pada order miliknya | baca |
| `orders` | insert (sebagai `customer_id`), baca miliknya | baca order `searching` dengan `partner_id is null` sesuai tipe (bila verified & online), order `searching` yang `partner_id`-nya dirinya (Servis Berkala pilihan), + order miliknya | semua |
| `partner_presence` | — (hanya jarak via RPC `nearby_partners`) | baca/tulis baris miliknya | baca |
| `partner_locations` | baca untuk order miliknya | insert/update untuk order miliknya yang aktif | baca |
| `reviews` | insert untuk order completed miliknya, satu kali | baca tentang dirinya | baca |
| `messages` | baca order miliknya, tulis lewat RPC | baca percakapannya sendiri, tulis lewat RPC | baca |
| `service_catalog` | baca | baca | CRUD |
| `quiz_questions` | — | — (hanya via RPC) | CRUD |
| `dealers` | baca | baca | CRUD |
| `dealer_bookings` | baca miliknya (tulis hanya via RPC) | — | baca |
| `favorites` | baca miliknya (tulis hanya via RPC) | — | baca |
| `saved_addresses`, `emergency_contacts` | kelola miliknya | — | — (admin pun tidak membaca) |

`update` pada `orders` dari klien tidak diizinkan sama sekali; semuanya lewat RPC di 3.4.

### 3.6 Storage

| Bucket | Akses | Path |
|---|---|---|
| `avatars` | publik baca, tulis ke folder sendiri | `{user_id}/avatar.jpg` |
| `order-photos` | privat; pelanggan & mitra order terkait, via signed URL | `{order_id}/issue-*.jpg`, `{order_id}/proof-*.jpg` |
| `partner-docs` | privat; pemilik folder + admin, diunduh dengan sesi login (tanpa tautan) | `{user_id}/{doc_type}-{uuid}.jpg` |

Semua foto dikompres di klien: `image_picker(maxWidth: 1280, imageQuality: 70)`.

### 3.7 Odometer & pengingat servis (layar 17, 39)

Pengingat servis cukup berupa **target km**: "Ganti oli berikutnya di 14.450 km". Pengguna mencocokkannya sendiri
dengan odometer di kendaraannya. **Tidak ada hitung mundur hari, tidak ada perkiraan km, tidak ada notifikasi terjadwal.**

Dari mana angkanya:
1. **Tambah Kendaraan (39):** "Kilometer saat servis terakhir" + tanggal (opsional), berlaku untuk semua paket. Kalau
   kosong, Beranda & Garasi mengajak "Isi km servis terakhir untuk melihat pengingat", dan layar 17 punya tombol
   "Isi Km" per paket. Isian sendiri bisa diubah/dihapus selama paketnya belum pernah dikerjakan lewat MontirGo.
2. **Setiap servis lewat MontirGo:** mitra mengisi **Odometer (km)** di form "Selesai" (wajib untuk `routine`,
   opsional untuk `emergency`). Angka ini otomatis jadi `last_service_km` untuk paket yang dikerjakan
   (trigger `orders_catat_servis`, hanya `routine`). Servis di **dealer** sudah termasuk oli & filter, jadi mengisi
   semua paket berkala kendaraan itu (trigger `dealer_bookings_catat_servis`).
3. Pelanggan tidak pernah diminta memperbarui km.

```
target_km = last_service_km + interval_km      (contoh: 12.450 + 2.000 = 14.450 km)
```

- Layar 17 per item: nama servis, **"Berikutnya di 14.450 km"**, keterangan "Terakhir: 12.450 km · 12 Des 2026",
  dan tombol "Jadwalkan Servis" (ke layar 45, paket sudah terpilih). Tanpa lingkaran progres.
- "Sudah waktunya" (merah) hanya muncul bila odometer yang **tercatat** saat servis lain sudah mencapai targetnya.
- `last_odometer()` (batas km jatah gratis) ikut menghitung km yang diisi pelanggan.
- Header layar 17: "Km servis terakhir 12.450 km" (angka asli, bukan odometer saat ini).
- Contoh interval di seed (perlu dicek ke buku pedoman kendaraan, bukan angka resmi): ganti oli motor 2.000 km,
  ganti oli mobil 5.000 km, servis berkala motor 4.000 km, servis berkala mobil 10.000 km.

### 3.8 Seed demo

- Akun: `demo.pelanggan@…`, `demo.mitra@…` (montir, verified, motor & mobil), `demo.derek@…` (towing, verified),
  `admin@…`, satu mitra `pending_verification`.
- **Kata sandi tidak pernah masuk repo (repo publik).** `supabase/seed.sql` (di-commit) berisi data contoh dan
  placeholder `GANTI_SAAT_SETUP`; kata sandi asli ada di `supabase/seed.local.sql` yang masuk `.gitignore`, atau akun
  dibuat lewat dashboard Supabase. Tombol Demo Pelanggan/Mitra membaca kata sandi dari `--dart-define=DEMO_PASSWORD=…`,
  bukan dari kode. **Akun admin tidak punya tombol demo** dan kata sandinya hanya diketahui pemilik proyek.
- `service_catalog` berisi ±10 paket (ganti oli, tune-up, aki, ban bocor, darurat motor/mobil, derek).
- **Tanpa koordinat tetap** (diputuskan 19 Des). 3–5 mitra contoh (`profiles.is_demo = true`, `is_online = true`, baris
  `partner_presence`) dan semua dealer seed disimpan dengan koordinat sementara. Saat **Demo Pelanggan** login dan GPS
  didapat, aplikasi memanggil RPC `demo_place_near_me(lat, lng)` yang memindahkan mitra contoh & dealer ke sebaran acak
  0,5–3 km dari posisi itu. Jadi demo berjalan di mana pun (kelas, rumah, ruang dosen). Tombol yang sama ada di
  Pengaturan → bagian "Demo" (hanya bila `kShowDemoTools`).
- 40 soal kuis contoh (15 dari riset + tambahan), ditandai perlu ditinjau dosen.
- 4–6 dealer pelesetan, ikut dipindahkan oleh `demo_place_near_me` (mis. "AHAZZ Sinar Jaya Motor", "AHAZZ Kaliurang", "Hondo Motor Magelang"
  untuk Honda; satu dealer mobil fiktif untuk Toyota). Honda Beat milik `demo.pelanggan` diisi jatah gratis 4×, terpakai 1,
  batas 16.000 km (odometer terakhirnya 12.450 km), supaya kartu "Pakai jatah gratis" langsung tampil saat demo. Angka harga dealer adalah contoh.

### 3.9 Catatan implementasi M1 (20 Des)

`supabase/schema.sql` mengikuti bagian 3.1–3.6 untuk Lapis 1, dengan penyesuaian berikut:

- **Profil mitra tidak terbuka untuk semua pengguna.** Policy `profiles` hanya mengizinkan membaca diri sendiri,
  lawan pada order bersama, atau admin. Layar Pilih Mitra memakai RPC `nearby_partners` (nama, avatar, rating, jarak),
  jadi nomor HP mitra tidak ikut terbaca (UU PDP: data minimal).
- **`orders.package_id` wajib** untuk semua jenis layanan (darurat memakai paket kendala). Dari paket inilah jenis
  kendaraan & tarif dasar order diketahui.
- **`orders.cancel_note`** ditambahkan: `cancel_reason` berisi kode (`customer` / `no_partner` / `partner_declined`),
  `cancel_note` berisi alasan bebas dari dialog batal. `cancel_order` sendiri yang memutuskan `no_partner` bila waktu
  mencari sudah habis.
- **Trigger `prepare_new_order`** (baru) merapikan setiap order yang di-insert aplikasi: status `searching`, kolom harga
  final/pembatalan dikosongkan, `search_expires_at` diisi server, dan mitra hanya boleh diisi untuk Servis Berkala.
- **Bayar di awal** (22 Des 2026, seperti ojek online): `payment_method` dipilih saat memesan. Digital → trigger mengisi
  `payment_status = 'held'` dan `held_amount = estimated_price` (simulasi payment gateway). `update_order_status` ke
  `completed` mengubahnya menjadi `paid` untuk Tunai dan untuk digital yang dananya cukup; bila harga final melebihi
  `held_amount`, status tetap `held` sampai `pay_order` melunasi kekurangannya. Order batal → `refunded`; order yang
  dicarikan mitra lain tetap menahan dananya. Sisa dana (`held_amount - final_price`) dihitung aplikasi sebagai kembalian.
- **Masa percobaan berakhir** dihitung dari jumlah order `completed` mitra di tabel `orders`, bukan kolom
  `probation_jobs_done` (yang baru ada bersama `partner_applications` di Lapis 2). Ditambah `profiles.verified_at`
  untuk tinjauan 30 hari.
- **Penjaga kolom profil** (`guard_profile_update`) hanya berlaku untuk perubahan dari aplikasi (role `authenticated`).
  Fungsi server dan SQL Editor tidak terhalang, sehingga trigger rating dan seed tetap bisa memperbarui profil.
- `demo_place_near_me` memindahkan mitra contoh dan, sejak M7, juga dealer.
  Bucket `partner-docs` ditambahkan di M6.
- **Pendaftaran mitra** (M6, 22 Des 2026). Tidak dibuat: `nib_number`, `service_area`, `expires_on`,
  `probation_jobs_done`, SKCK, dan log akses dokumen. Ditambah: `photo_code` (kode di foto kerja), `tools`, referensi
  bengkel, dan `mechanic_name`. Isian disimpan lewat `save_application` / `save_document`; pengajuan yang ditolak dibuka
  lagi dengan `restart_application` setelah 7 hari; `demo_reset_application` khusus akun demo. Soal kuis dibagi per
  cakupan (umum, motor, mobil, derek), 5 soal per kategori.
- **Foto pengajuan** diunduh dengan sesi login admin, bukan signed URL, supaya tidak ada tautan yang bisa disebarkan.
  Penghapusan foto setelah keputusan dilakukan aplikasi admin karena SQL tidak bisa menghapus file Storage.
- **Masa percobaan mitra derek**: batas 3 order/hari tetap berlaku, tetapi aturan "hanya layanan ringan" tidak, karena
  semua paket derek bukan layanan ringan.

---

## 4. Tarif & estimasi (desain sendiri)

```
emergency : base_price(paket kendala, motor/mobil) + Rp3.000 × jarak_mitra_ke_pelanggan (km, dibulatkan ke atas)
routine   : base_price(paket) + biaya kunjungan Rp10.000
towing    : Rp150.000 + Rp15.000 × jarak(pickup → dropoff)
diagnosa  : Rp25.000 + biaya jarak darurat   (order montir yang dieskalasi ke derek, 2.4)
```

Jarak memakai Haversine (garis lurus) dikali faktor jalan 1,3 — angka ini disebut jelas di UI sebagai "estimasi".
Harga final diisi mitra saat Selesai; bila berbeda > 20% dari estimasi, aplikasi menampilkan catatan ke pelanggan.

**Potongan aplikasi: 10%** (diputuskan 17 Des 2026). Saat order `completed`, RPC `update_order_status` mengisi
`platform_fee = round(final_price × 0,10)` dan `partner_earning = final_price − platform_fee`. Layar Pendapatan
menjumlahkan `partner_earning`. Biaya jarak ikut dihitung dalam `final_price`, jadi juga kena potongan 10%.
Tarif dasar ditetapkan platform (`service_catalog`), mitra tidak bisa mengubahnya (layar 41 Layanan & Tarif).
Layar 41 menulis langsung ke `partner_services` dan `profiles` lewat RLS yang sudah ada, tanpa RPC: layanan baru ditambah
dulu, baru yang lama dihapus, lalu radius dan jenis kendaraan. Aman diulang bila koneksi putus di tengah.

---

## 5. Paket Flutter & layanan (semua gratis)

Aturan: **hanya library open-source dan layanan free tier tanpa kartu kredit.** Library berjalan di dalam aplikasi,
jadi tidak punya kuota. Lisensi di bawah perlu dicek ulang di pub.dev sebelum dicantumkan di laporan.

### 5.1 Paket inti (M0–M5)

| Paket | Fungsi | Lisensi |
|---|---|---|
| `supabase_flutter` | Auth, database, realtime, storage | MIT |
| `provider` | State management | MIT |
| `flutter_map` + `latlong2` | Peta OpenStreetMap, pinch/zoom | BSD-3 · Apache-2.0 |
| `geolocator` · `geocoding` | GPS · koordinat ↔ alamat (geocoder bawaan HP, gratis tanpa API key) | MIT |
| `image_picker` | Kamera/galeri | BSD-3 |
| `flutter_local_notifications` | Notifikasi lokal saat status berubah | BSD-3 |
| `shared_preferences` | Onboarding, tema | BSD-3 |
| `intl` | Format Rupiah & tanggal | BSD-3 |
| Ikon Phosphor (font dibundel) | Ikon. Paket `phosphor_flutter` 2.1.0 belum bisa dikompilasi di Flutter 3.47 (`IconData` kini final), jadi font Regular/Fill disalin ke `assets/fonts/phosphor/` dan dipakai lewat `lib/core/app_icons.dart` (dibuat oleh `tool/generate_app_icons.py`) | MIT |
| `url_launcher` | Telepon/WhatsApp mitra, Buka Navigasi | BSD-3 |
| `skeletonizer` | Skeleton saat memuat (MASTER.md bagian 5) | MIT |
| `cached_network_image` | Cache foto profil & foto order | MIT |
| `fl_chart` | Grafik pendapatan harian (layar 10) | MIT |

Font **Plus Jakarta Sans dibundel sebagai aset** (`assets/fonts/`, file TTF Regular/Medium/SemiBold/Bold dari Google Fonts,
lisensi OFL), ditambah **Red Hat Mono SemiBold** (OFL) untuk pelat nomor & kode booking (DESIGN.md), dan didaftarkan di `pubspec.yaml`, supaya tampilan tidak bergantung internet saat demo.

**Atribusi OpenStreetMap wajib** (lisensi ODbL & kebijakan tile OSM): pasang `RichAttributionWidget` berisi
"© OpenStreetMap contributors" di setiap peta, dan isi `userAgentPackageName` dengan id paket aplikasi.

### 5.2 Paket polish demo (setelah M5 lolos latihan)

| Paket | Fungsi | Lisensi |
|---|---|---|
| `flutter_map_animations` | Ikon mitra bergerak halus di peta Lacak | MIT |
| `flutter_animate` | Animasi singkat saat status berubah / kartu muncul | BSD-3 |
| `lottie` | Animasi Mencari Montir & Servis Selesai (aset gratis LottieFiles, cek lisensi tiap aset) | MIT |
| `flutter_native_splash` · `flutter_launcher_icons` | Splash & ikon aplikasi MontirGo (dev dependency) | MIT |

### 5.3 Paket Lapis 2–3 & opsional

| Paket | Fungsi | Kapan |
|---|---|---|
| (tanpa paket) | QR kode booking di layar 44 dibuat sendiri di `lib/core/qr_kecil.dart` (versi 1-M, maks. 20 karakter) | M7 Dealer Resmi |
| `share_plus` (BSD-3) | Menu Bagikan HP: lokasi (SOS) dan invoice (gambar PNG) | M7 |
| `http` (BSD-3) + server demo OSRM | Garis rute mengikuti jalan; **wajib fallback** ke garis lurus bila gagal | Opsional |

### 5.4 Layanan online (free tier, tanpa kartu kredit)

| Layanan | Dipakai untuk | Catatan |
|---|---|---|
| **Supabase** | Backend utama | Pause setelah 7 hari tanpa aktivitas, lihat GitHub Actions |
| **OpenStreetMap tiles** | Peta | Gratis dengan atribusi & User-Agent; jangan unduh massal |
| **GitHub** | Repo **publik** (diputuskan 19 Des) + riwayat commit untuk dosen | Actions tanpa batas menit untuk repo publik. Tidak ada kunci atau kata sandi yang di-commit (lihat 3.8 & risiko) |
| **GitHub Actions** | (1) build APK otomatis tiap push ke `main`; (2) **cron mingguan** yang memanggil Supabase (mis. `select` ringan lewat REST) supaya proyek tidak ter-pause | URL & anon key disimpan di GitHub Secrets |
| **Sentry** (paket Developer) | Laporan crash saat latihan demo (`sentry_flutter`, MIT) | Opsional, dipasang di M8 bila sempat |
| **LottieFiles** | Aset animasi gratis | Cek lisensi tiap aset |

Kuota free tier bisa berubah: cek halaman harga saat mendaftar dan **batalkan bila diminta kartu kredit**.

### 5.5 Tidak dipakai

`google_fonts` (mengunduh font saat runtime), `hive` (cukup Supabase + SharedPreferences), `go_router`, `riverpod`,
code generator, Firebase/FCM & OneSignal (backend kedua; notifikasi saat aplikasi tertutup adalah non-goal),
Google Maps/Mapbox (butuh kartu kredit atau API key berbayar), API AI, Codemagic (GitHub Actions sudah cukup).

---

## 6. Milestone (target presentasi pertengahan Januari 2027)

| # | Milestone | Isi | Selesai bila | Target |
|---|---|---|---|---|
| M0 | Fondasi | `git init` + repo GitHub, proyek Flutter, `pubspec`, struktur folder, tema light/dark, widget dasar, `formatRupiah` + tes unit kecil | App jalan di HP, tema sesuai MASTER.md | 20 Des |
| M1 | Database | `supabase/schema.sql` (enum, tabel Lapis 1, RLS, fungsi, bucket) + `seed.sql` | Skrip jalan bersih di proyek Supabase baru; uji RLS manual lewat SQL editor | 22 Des |
| M2 | Auth | Onboarding, Masuk, Daftar (pilih peran), tombol Demo, `AuthGate`, izin lokasi | Login dua akun demo membuka beranda yang benar | 24 Des |
| M3 | Darurat sisi pelanggan | Beranda peta + sheet, form darurat + foto, estimasi, Mencari, Tidak Ditemukan, Batal | Order masuk ke DB dengan status `searching` | 28 Des |
| M4 | Mode mitra + realtime | Toggle online, order masuk, `accept_order`, Order Aktif, tracking + simulasi, notifikasi lokal | **Demo 2 HP end-to-end** sampai `completed` | 2 Jan |
| M5 | Selesai & riwayat | Bayar simulasi, rating, Pesanan, Garasi (`Dismissible`), Pendapatan, Akun, Pengaturan (tema) | Lapis 1 lengkap & stabil — **titik aman untuk presentasi** | 5 Jan |
| M6 | Lapis 2 | Pintu Servis Berkala (45) + Servis Berkala via mitra, Derek, eskalasi, chat, pendaftaran mitra + kuis + admin | Tiap fitur bisa didemokan sendiri | 11 Jan |
| M7 | Lapis 3 (pilih yang sempat) | **Dealer Resmi (42–44, simulasi)**, pengingat servis, favorit, alamat tersimpan, SOS/bagikan lokasi, invoice | Dealer: booking → tiket → simulasi status sampai Selesai | bila waktu ada |
| M8 | Persiapan demo | Build APK release, skrip demo, cek Supabase aktif H-1, cadangan rekaman video | Latihan penuh 2× tanpa error | H-2 presentasi |

Urutan di M7 bila waktu terbatas: Dealer Resmi dulu (paling menonjol untuk SDGs & presentasi), lalu pengingat servis.
Bila M7 tidak sempat, kartu "Dealer Resmi" di layar 45 tetap tampil dengan label "Segera hadir" (nonaktif + penjelasan).

Aturan: M6 tidak dimulai sebelum M5 lolos latihan demo sekali. Bila waktu mepet, Lapis 2 dipotong dari
belakang (chat dan pendaftaran mitra bisa ditunjukkan sebagai layar + alur admin sederhana).

---

## 7. Pengujian

- **Unit test** (Dart): `formatRupiah`, `haversineKm`, hitung estimasi, target km pengingat, transisi status yang boleh tampil di tombol mitra.
- **SQL**: skrip `supabase/tests.sql` berisi skenario RLS (mitra belum verified gagal online; dua mitra
  `accept_order` bersamaan, hanya satu berhasil; pelanggan tidak bisa batal saat `in_progress`; order Darurat yang dibatalkan mitra muncul lagi untuk mitra lain;
  order Servis Berkala yang ditolak mitra menjadi `cancelled` dan tidak terlihat mitra lain; pelanggan tidak bisa
  membaca `partner_presence`; booking dealer ditolak bila slot penuh atau jatah gratis habis).
- **Manual**: checklist alur demo di 2 perangkat, dijalankan di akhir M4, M5, M6, dan M8.

---

## 8. Risiko & mitigasi

| Risiko | Mitigasi |
|---|---|
| GPS di dalam ruangan meleset / tidak dapat sinyal | Tombol simulasi perjalanan; bila GPS gagal > 10 detik tampil banner "Lokasi belum ditemukan" + **Pilih di Peta / Masukkan Alamat Manual** (layar 26), tanpa lokasi default tetap |
| Supabase ter-pause atau jaringan tempat presentasi jelek | Cron mingguan GitHub Actions memanggil Supabase; cek H-1, hotspot HP cadangan, rekaman video demo |
| Realtime terputus | `aliranAwet` (`core/aliran.dart`) menyambung ulang sendiri; Beranda mitra juga memuat ulang tiap 15 detik dan saat app kembali ke foreground |
| Internet putus | `KoneksiProvider` mencoba menyambung ke server tiap 8 detik; dua kali gagal → banner "Tidak ada koneksi internet" di semua layar, data terakhir tetap tampil, dan layar (mixin `SaatPulih`) memuat ulang saat pulih |
| Tile OSM lambat / diblokir | Set `userAgentPackageName` + atribusi OSM, zoom awal dekat agar tile sedikit |
| Waktu tidak cukup | Urutan lapis + titik aman M5 |
| Kunci atau kata sandi bocor di repo publik | `--dart-define` + `.env` & `seed.local.sql` di `.gitignore`; hanya anon key di aplikasi (aman karena RLS); `service_role` key tidak pernah dipakai di aplikasi maupun repo; cek `git diff --staged` sebelum commit |

---

## 9. Hal terbuka (butuh jawabanmu)

1. **Tanggal presentasi pasti** — milestone di atas mengasumsikan pertengahan Januari.
2. **Kata "terenkripsi" di teks persetujuan PDP**: saran saya dihapus saja untuk MVP (tidak perlu klaim yang belum dicek).
3. ~~**Lokasi default demo**~~ — **dihapus 19 Des:** tidak ada koordinat tetap. Data contoh dipindah ke sekitar pengguna lewat `demo_place_near_me`, GPS gagal → pilih lokasi manual (lihat 3.8 & risiko).
4. ~~**Repo git**~~ — **diputuskan 19 Des:** `git init` + repo GitHub **publik** di M0 (lihat 5.4 dan aturan kata sandi di 3.8).
