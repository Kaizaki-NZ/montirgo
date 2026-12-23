# Database Supabase

| File | Isi | Di-commit? |
|---|---|---|
| `schema.sql` | Enum, tabel Lapis 1, RLS, trigger, fungsi RPC, realtime, bucket storage | ya |
| `seed.sql` | Akun demo, katalog layanan & tarif, mitra contoh, garasi, riwayat order | ya, **tanpa kata sandi** |
| `seed.local.sql` | Salinan `seed.sql` berisi kata sandi asli | **tidak** (`.gitignore`) |
| `migrasi/` | Perubahan untuk proyek yang sudah berjalan, urut tanggal (isinya sudah termasuk di `schema.sql`) | ya |
| `tests.sql` | Uji RLS & RPC (334 pengecekan), di-rollback di akhir | ya |

## Menyiapkan proyek Supabase baru

1. Buat proyek di [supabase.com](https://supabase.com) (paket Free, tanpa kartu kredit).
2. **SQL Editor → New query**, tempel isi `schema.sql`, lalu **Run**.
3. Salin `seed.sql` menjadi `seed.local.sql`. Di bagian 0, ganti `GANTI_SANDI_DEMO` dan
   `GANTI_SANDI_ADMIN` dengan kata sandi asli (minimal 8 karakter). Tempel isinya di SQL Editor, lalu **Run**.
   Bila placeholder belum diganti, skrip berhenti dengan pesan error dan tidak menyimpan apa pun.
4. Tempel isi `tests.sql`, lalu **Run**. Hasil yang diharapkan: tabel berisi `SEMUA TES LULUS`.
   Daftar `LULUS: ...` muncul di tab pesan (notice).
5. **Project Settings → API Keys**: salin Project URL dan kunci `anon` (atau `publishable`, sama-sama bisa)
   ke `env.json` (lihat README utama). Kata sandi demo yang sama dipakai sebagai `DEMO_PASSWORD`.
   Jangan pakai kunci `service_role`/`secret`.
6. **Authentication → Sign In / Providers → Email**: untuk demo, matikan **Confirm email** supaya akun yang
   didaftarkan dari aplikasi langsung masuk. Untuk rilis publik, nyalakan: tanpa itu siapa pun bisa mendaftar
   memakai email orang lain. Aplikasi sudah menangani keduanya.
7. **Authentication → URL Configuration → Redirect URLs**: tambahkan `id.montirgo.montirgo://akun`. Tautan
   "Lupa kata sandi" dan konfirmasi email membuka aplikasi lewat alamat ini.
8. Email bawaan Supabase hanya untuk uji coba (jumlahnya dibatasi, dan hanya ke alamat anggota tim proyek).
   Untuk pengguna sungguhan, pasang SMTP sendiri di **Authentication → Emails → SMTP Settings**.

`DEMO_PASSWORD` ikut terbawa di APK supaya tombol Demo bekerja, jadi siapa pun yang membongkar APK bisa
membacanya. Karena itu kata sandi admin sengaja dibuat terpisah dan tidak pernah ada di aplikasi.

`schema.sql` dan `seed.sql` ditulis untuk proyek yang masih kosong. Untuk mengulang dari awal,
buat proyek baru (atau hapus skema `public` dan akun di Authentication).

## Memperbarui proyek yang sudah berjalan

Jalankan file di `migrasi/` yang belum pernah dijalankan, urut tanggal: **SQL Editor → New query**, tempel seluruh isinya,
lalu **Run**. Data yang ada tidak dihapus, dan file aman dijalankan dua kali. Setelah itu jalankan `tests.sql` untuk memastikan.

| File | Isi |
|---|---|
| `2026-12-22_bayar_di_awal.sql` | Metode bayar dipilih saat memesan; dana digital ditahan sampai mitra menekan Selesaikan |
| `2026-12-22_eskalasi_derek.sql` | Mitra menyarankan derek, pelanggan menyetujui atau menolak |
| `2026-12-22_chat.sql` | Chat per order antara pelanggan dan mitranya |
| `2026-12-22_pendaftaran_mitra.sql` | Pendaftaran mitra, 40 soal kuis, verifikasi admin, bucket `partner-docs`, pengajuan contoh Dedi |
| `2026-12-23_dealer_resmi.sql` | Dealer Resmi (simulasi): 6 dealer contoh, slot jam, booking, jatah servis gratis |
| `2026-12-23_batas_km_jatah.sql` | Jatah servis gratis ditolak bila odometer terakhir melewati batas km; batas Beat contoh menjadi 16.000 km |
| `2026-12-23_pengingat_servis.sql` | Pengingat servis: km terakhir per kendaraan dan paket |
| `2026-12-23_mitra_favorit.sql` | Mitra favorit pelanggan |
| `2026-12-23_alamat_kontak_darurat.sql` | Alamat tersimpan dan kontak darurat |
| `2026-12-23_perbaikan_audit.sql` | Satu order langsung per mitra, mitra yang menutup aplikasi, dan batas harga |
| `2026-12-24_perbaikan_qa.sql` | Harga dihitung server, persetujuan harga, isian divalidasi, order masuk sesuai radius, hapus akun |

## Akun demo

| Email | Peran | Keterangan |
|---|---|---|
| `demo.pelanggan@montirgo.test` | pelanggan | Rina Wulandari; Garasi: Honda Beat (jatah servis gratis 4×, terpakai 1) & Toyota Avanza; 3 order selesai |
| `demo.mitra@montirgo.test` | mitra montir | Budi Santoso; terverifikasi, online, motor & mobil, rating 4,67 |
| `demo.derek@montirgo.test` | mitra derek | Agus Pratama; terverifikasi, online |
| `mitra.baru@montirgo.test` | mitra montir | Dedi Kurniawan; menunggu verifikasi (isi layar admin). Pengajuan contohnya tidak punya file foto; "Ulangi Pendaftaran (alat demo)" mengembalikannya ke langkah Dokumen |
| `admin@montirgo.test` | admin | kata sandi terpisah, tanpa tombol demo |

Ditambah 3 mitra contoh (Slamet, Bengkel Joko Maju, Hendra) yang kata sandinya acak, jadi tidak bisa dipakai login.
Semua mitra demo dan 6 dealer contoh dipindah ke 0,5–3 km dari posisi HP saat Demo Pelanggan memanggil `demo_place_near_me`.

## Aturan penting (ringkas)

- Aplikasi **tidak boleh** mengubah tabel `orders` langsung. Perubahan status hanya lewat RPC:
  `accept_order`, `update_order_status`, `cancel_order`, `pay_order`.
- Order baru dibuat dengan `insert` biasa. Trigger `prepare_new_order` memaksa status `searching`,
  mengosongkan kolom yang hanya boleh diisi mitra/server, dan mengisi batas waktu mencari.
- Chat (`messages`) hanya bisa dibaca langsung; mengirim lewat `send_message` dan hanya selama order ditangani mitra.
  Bila order berpindah mitra, mitra baru tidak melihat percakapan dengan mitra sebelumnya.
- Posisi semua mitra (`partner_presence`) privat. Pelanggan hanya menerima **jarak** lewat `nearby_partners`,
  dan posisi mitranya sendiri lewat `partner_locations` selama order berjalan.
- Pendaftaran mitra: `partner_applications`, `partner_documents`, dan `quiz_attempts` hanya bisa dibaca pemilik dan admin;
  perubahan lewat `save_application`, `save_document`, `start_quiz`, `submit_quiz`, `submit_application`, dan
  `review_application` (admin). Soal dan kunci jawaban (`quiz_questions`) hanya bisa dibaca admin.
- SQL tidak bisa menghapus file di Storage. Setelah keputusan, aplikasi admin yang menghapus foto KTP & selfie (disetujui)
  atau semua foto (ditolak). Bila gagal, tombol "Hapus Sisa Foto" muncul di Detail Verifikasi.
- Dealer Resmi: `dealers` hanya bisa dibaca; `dealer_bookings` hanya bisa dibaca pemilik dan admin. Perubahan lewat
  `create_dealer_booking`, `reschedule_dealer_booking`, `cancel_dealer_booking`, dan `advance_dealer_booking` (simulasi).
  Jatah gratis baru berkurang saat servis selesai, jadi booking yang batal tidak menghabiskannya. Jatah ditolak bila
  odometer terakhir sudah melewati `free_service_max_km`.
- Kolom `role`, `verification_status`, `is_probation`, `rating_*` hanya bisa diubah admin atau fungsi server.

Pesan error RPC sudah dalam Bahasa Indonesia, jadi bisa langsung ditampilkan di SnackBar.

## Uji lokal (opsional)

Skrip diuji di image Docker `supabase/postgres:17.12.0.010`. Image itu memakai skema auth versi lama
(tanpa `auth.identities`) dan belum punya tabel storage, jadi bagian itu ditiru dengan skrip kecil di luar repo.
Akibatnya, **login akun seed lewat aplikasi baru terbukti di M2** saat dicoba ke proyek Supabase asli.
