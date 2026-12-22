# MontirGo — Product Requirements Document (PRD)

Versi 1.0 · 18 Desember 2026 · Status: **draf, menunggu persetujuan bersama desain teknis**

Dokumen ini menjawab **apa** yang dibangun dan **mengapa**. Rincian **bagaimana** ada di dokumen lain:

| Dokumen | Isi |
|---|---|
| [`2026-12-17-desain-teknis.md`](2026-12-17-desain-teknis.md) | Arsitektur, skema database, RPC, RLS, tarif, milestone |
| [`../design-system/montirgo/ALUR.md`](../design-system/montirgo/ALUR.md) | Peta alur, istilah, status per jenis pesanan |
| [`../design-system/montirgo/MASTER.md`](../design-system/montirgo/MASTER.md) | Pedoman UI, token, catatan per layar Stitch |
| [`research/2026-12-17-persyaratan-pendaftaran-mitra.md`](research/2026-12-17-persyaratan-pendaftaran-mitra.md) | Riset dokumen & verifikasi mitra |

---

## 1. Ringkasan

MontirGo adalah aplikasi Flutter yang mempertemukan pengendara motor dan mobil dengan montir keliling, bengkel UMKM,
dan penyedia derek di sekitarnya. Satu aplikasi melayani tiga kebutuhan: **Darurat** (mogok di jalan), **Servis Berkala**
(dijadwalkan, lewat mitra atau Dealer Resmi), dan **Derek**. Ada dua peran utama, Pelanggan dan Mitra, ditambah Admin
untuk verifikasi mitra.

Konteks: tugas mata kuliah Pemrograman Mobile, dikerjakan sendiri, dinilai dosen sekitar pertengahan
Januari 2027; **demo live di 2 HP dilakukan bila lolos penilaian**, jadi aplikasi harus siap didemokan di tempat mana pun. Semua layanan memakai free tier tanpa kartu kredit.

## 2. Masalah

- **Pengendara yang mogok** tidak tahu montir terdekat, berapa biayanya, dan kapan montir tiba. Mereka bergantung pada
  bertanya ke orang sekitar atau mendorong kendaraan ke bengkel.
- **Montir independen dan bengkel UMKM** tidak punya saluran digital untuk menerima order di luar pelanggan tetap,
  sementara platform besar umumnya hanya melayani merek atau jaringan tertentu.
- **Servis berkala** sering terlewat karena pemilik tidak ingat kapan servis terakhir, dan pemilik kendaraan baru harus
  membuka aplikasi tiap merek untuk memakai jatah servis gratis dari dealer.

Bila tidak diselesaikan: pengendara kehilangan waktu dan membayar harga yang tidak jelas; montir kecil kehilangan
penghasilan. Keterkaitan SDGs: **8** (pekerjaan layak bagi montir & UMKM) dan **9** (digitalisasi layanan servis & derek).

## 3. Pengguna

| Persona | Kebutuhan utama |
|---|---|
| **Pelanggan komuter / mahasiswa** (motor, kadang mobil) | Bantuan cepat saat mogok, biaya jelas sejak awal, tahu posisi montir |
| **Pemilik kendaraan baru** | Memakai jatah servis gratis dealer tanpa aplikasi tambahan |
| **Montir keliling** | Order di sekitar, pendapatan jelas, satu tombol untuk tiap tahap kerja sambil di jalan |
| **Bengkel UMKM** | Pesanan servis berkala terjadwal |
| **Penyedia derek** | Order derek dengan titik jemput & tujuan yang jelas |
| **Admin MontirGo** | Memeriksa dokumen dan kelayakan mitra sebelum mitra bisa bekerja |

## 4. Tujuan

Karena ini proyek kuliah tanpa pengguna sungguhan, keberhasilan diukur saat demo dan pengujian, bukan dengan data pasar.

| # | Tujuan | Ukuran |
|---|---|---|
| G1 | Alur Darurat berjalan end-to-end di 2 HP | Pesan → mitra menerima → lacak → selesai → bayar → ulasan, **tanpa error** di 2 latihan penuh berturut-turut |
| G2 | Pengguna baru paham tanpa dipandu | Teman yang belum pernah melihat aplikasi bisa memesan Darurat dalam **≤ 60 detik** dan menjawab "berapa biayanya" & "montir di mana" |
| G3 | Mitra paham langkah kerjanya | Teman yang berperan mitra menyelesaikan order dari Terima sampai Selesai **tanpa bertanya** tombol mana yang ditekan |
| G4 | Aturan penting tidak bisa diakali dari klien | Semua skenario di `supabase/tests.sql` lulus (mis. dua mitra menerima bersamaan → hanya satu berhasil) |
| G5 | Kode bisa dipertanggungjawabkan | Setiap layar dapat dijelaskan dengan pola `Screen → Provider → Service → Supabase` saat ditanya dosen |

## 5. Non-goals

| Tidak dibuat | Alasan |
|---|---|
| Pembayaran sungguhan (Midtrans, e-wallet) | Butuh akun bisnis; simulasi Tunai/Digital (termasuk dana ditahan) cukup untuk menunjukkan alur |
| Notifikasi saat aplikasi tertutup (FCM) dan tracking latar belakang | Menambah kerumitan dan izin; demo berlangsung dengan aplikasi terbuka |
| Diagnosa kerusakan dengan AI | Di luar cakupan mata kuliah; cukup unggah foto |
| Integrasi dengan sistem dealer sungguhan | Tidak ada API publik; Dealer Resmi disimulasikan dengan nama pelesetan |
| Verifikasi identitas otomatis (API KYC, Dukcapil) | Berbayar & butuh perjanjian; diganti review manual admin |
| Rute jalan sebenarnya (OSRM/Google Directions) | Haversine × 1,3 sudah cukup sebagai estimasi dan bebas biaya |
| iOS dan web | Presentasi memakai HP Android |

## 6. User stories

### Pelanggan
1. Sebagai pengendara yang mogok, saya ingin memanggil montir terdekat dari lokasi GPS saya, supaya tidak perlu mencari bengkel sendiri.
2. Sebagai pengendara yang mogok, saya ingin melihat estimasi biaya sebelum memesan, supaya tidak kaget saat membayar.
3. Sebagai pelanggan, saya ingin melihat posisi montir dan perkiraan waktu tiba, supaya tahu harus menunggu berapa lama.
4. Sebagai pelanggan, saya ingin diberi tahu jelas bila tidak ada montir, beserta pilihan berikutnya, supaya tidak menunggu tanpa kepastian.
5. Sebagai pelanggan, saya ingin menyetujui atau menolak derek yang disarankan montir dengan rincian biaya, supaya keputusan ada di tangan saya.
6. Sebagai pelanggan, saya ingin menjadwalkan servis berkala dan memilih mitra berdasarkan jarak & rating.
7. Sebagai pemilik kendaraan baru, saya ingin memakai jatah servis gratis di Dealer Resmi dari MontirGo.
8. Sebagai pelanggan, saya ingin melihat target km servis berikutnya, supaya tidak lupa ganti oli.
9. Sebagai pelanggan, saya ingin melihat semua pesanan (mitra & dealer) dalam satu daftar dengan status yang sama bentuknya.
10. Sebagai pelanggan, saya ingin memilih Tunai atau Digital saat memesan, dan dana digital saya baru diteruskan setelah
    pekerjaan selesai. Setelah itu saya memberi ulasan.

### Mitra
11. Sebagai calon mitra, saya ingin mendaftar bertahap (dokumen → bukti keahlian → kuis), supaya tahu sampai mana pengajuan saya.
12. Sebagai mitra yang belum terverifikasi, saya ingin tahu mengapa belum bisa online dan apa yang terjadi berikutnya.
13. Sebagai mitra, saya ingin menyalakan "Siap Terima Order" dan menerima order di sekitar saya dengan **estimasi pendapatan bersih**.
14. Sebagai mitra, saya ingin satu tombol besar yang selalu menyebut langkah berikutnya, supaya mudah dipakai sambil di jalan.
15. Sebagai montir, saya ingin menandai "Butuh Derek" bila kendaraan tidak bisa diperbaiki di tempat.
16. Sebagai mitra, saya ingin melihat pendapatan bersih harian & mingguan.

### Admin
17. Sebagai admin, saya ingin memeriksa dokumen dan skor kuis calon mitra, lalu menyetujui, meminta revisi, atau menolak.

### Kasus tepi
- Dua mitra menekan Terima bersamaan → hanya satu yang mendapat order, yang lain melihat "Order sudah diambil mitra lain".
- Pelanggan menutup aplikasi saat mencari → order kedaluwarsa sendiri dan tidak terlihat mitra.
- GPS tidak dapat sinyal > 10 detik → beri tahu pengguna dan tawarkan Pilih di Peta / Masukkan Alamat Manual.
- Demo dijalankan di tempat mana pun → mitra & dealer contoh otomatis dipindah ke sekitar akun Demo Pelanggan.
- Internet putus → banner "Tidak ada koneksi", data terakhir tetap tampil, order aktif dimuat ulang saat kembali.
- Mitra membatalkan order Darurat → order kembali dicari ke mitra lain.

## 7. Kebutuhan

Prioritas mengikuti **lapis** di desain teknis: P0 = Lapis 1 (wajib untuk presentasi), P1 = Lapis 2, P2 = Lapis 3.

### P0 — Lapis 1 (target 5 Jan 2027)

| ID | Kebutuhan | Kriteria penerimaan |
|---|---|---|
| P0-1 | Onboarding 3 slide, Masuk, Daftar dengan pilih peran, tombol Demo Pelanggan/Mitra | Onboarding hanya tampil sekali; login membuka beranda sesuai peran; peran admin tidak bisa dipilih dari form |
| P0-2 | Beranda pelanggan: peta (pinch/zoom), `DraggableScrollableSheet`, kartu Pesanan Aktif, 3 layanan | Lokasi GPS terdeteksi otomatis; kartu Pesanan Aktif hanya muncul bila ada pesanan berjalan |
| P0-3 | Form Darurat: kendaraan, kendala (chip), foto opsional, estimasi biaya | Estimasi = harga paket + Rp3.000/km; foto dikompres (maks. 1280 px) |
| P0-4 | Pencarian mitra 3 menit dengan hitung mundur, batal, dan layar Tidak Ditemukan | Setelah 3 menit order `cancelled` (`no_partner`), tanpa biaya; layar menawarkan Cari Lagi / Pesan Derek |
| P0-5 | Mode mitra: toggle online, kartu order masuk dengan pendapatan bersih & hitung mundur 30 detik | Mitra belum terverifikasi ditolak database saat online; hanya order dalam radius & jenis yang cocok yang tampil |
| P0-6 | Terima order atomik | Dua mitra menerima bersamaan → hanya satu berhasil (diuji di `tests.sql`) |
| P0-7 | Order Aktif: satu tombol status (Berangkat → Sudah Sampai, Mulai Kerjakan → Selesai) | Hanya transisi sah yang diterima RPC; Selesai wajib foto bukti + harga final |
| P0-8 | Lacak realtime + tombol Simulasi Perjalanan (demo) | Posisi mitra bergerak di HP pelanggan; status baru memicu notifikasi lokal + getar |
| P0-9 | Pembayaran simulasi (Tunai/Digital) + rating & ulasan | Metode wajib dipilih sebelum memesan (Darurat, Servis Berkala, Derek). Digital ditahan sebesar estimasi, diteruskan ke mitra saat ia menekan Selesaikan, dan dikembalikan penuh bila batal. Tunai dianggap diterima saat Selesaikan. Bila harga final lebih besar dari dana ditahan, pelanggan membayar kekurangannya; rating memperbarui rata-rata mitra |
| P0-10 | Pesanan, Garasi (`Dismissible` + Urungkan), Pendapatan mitra, Akun, Pengaturan tema | Potongan 10% dihitung server; tema Terang/Gelap/Ikuti Sistem tersimpan |
| P0-11 | State memuat, kosong, dan gagal di setiap layar data | Sesuai MASTER.md bagian 5 |

### P1 — Lapis 2 (target 11 Jan 2027)

| ID | Kebutuhan | Kriteria penerimaan |
|---|---|---|
| P1-1 | Pintu Servis Berkala (layar 45) + booking via mitra pilihan | Mitra pilihan punya 2 jam untuk menerima; ditolak/kedaluwarsa → `cancelled`, tidak bocor ke mitra lain |
| P1-2 | Derek langsung | Estimasi Rp150.000 + Rp15.000/km; hanya mitra tipe derek yang melihat |
| P1-3 | Eskalasi montir → derek | Pelanggan melihat rincian biaya cek montir (Rp25.000 + jarak) + estimasi derek sebelum setuju |
| P1-4 | Chat per order | Hanya pelanggan & mitra order itu yang bisa membaca/menulis |
| P1-5 | Pendaftaran mitra bertahap + kuis + layar admin | Kunci jawaban kuis tidak pernah sampai ke klien; dokumen privat, dibuka admin lewat signed URL 60 detik |
| P1-6 | Masa percobaan mitra baru | Hanya layanan ringan, maks. 3 order/hari; selesai otomatis setelah ≥ 10 order & rating ≥ 4,0 |

### P2 — Lapis 3 (bila waktu ada)

| ID | Kebutuhan | Kriteria penerimaan |
|---|---|---|
| P2-1 | **Dealer Resmi (simulasi)**: pilih dealer, booking, tiket, simulasi status | Slot penuh & jatah gratis habis ditolak RPC; nama dealer pelesetan; bila tidak sempat, kartu tampil "Segera hadir" |
| P2-2 | Pengingat servis berbasis target km | "Ganti oli berikutnya di 14.450 km"; tanpa hitung mundur hari |
| P2-3 | Mitra favorit, alamat tersimpan, kontak darurat/SOS, invoice | Masing-masing bisa didemokan sendiri |

## 8. Kebutuhan non-fungsional

- **Biaya:** hanya library open-source dan layanan free tier tanpa kartu kredit (lihat bagian 8a).
- **Keamanan:** semua perubahan order lewat RPC; RLS di setiap tabel; hanya anon key di aplikasi (`--dart-define`).
- **Privasi (UU PDP 27/2022):** persetujuan terekam, NIK disimpan 4 digit terakhir, bucket dokumen privat,
  lokasi mitra tidak pernah dikirim ke pelanggan kecuali mitra yang sedang menangani pesanannya.
- **Aksesibilitas:** target sentuh ≥ 48 dp, teks ≥ 12 sp, status selalu teks + ikon + warna.
- **Perangkat:** Android, layar 360 dp ke atas, mode terang & gelap.
- **Bahasa:** Bahasa Indonesia santai-sopan, istilah sesuai ALUR.md bagian 4.

## 8a. Tech stack & open-source

Rincian paket, lisensi, dan waktu pemasangan ada di desain teknis bagian 5. Ringkasnya:

| Lapisan | Pilihan | Biaya |
|---|---|---|
| Aplikasi | Flutter + Dart, `provider` | Open-source (BSD-3 / MIT) |
| Backend | Supabase: Auth, PostgreSQL, Realtime, Storage | Free tier |
| Peta & lokasi | `flutter_map` + OpenStreetMap, `geolocator`, `geocoding` | Open-source; tile OSM gratis dengan **atribusi wajib** |
| UI & pengalaman | Phosphor Icons, Plus Jakarta Sans (OFL), `skeletonizer`, `fl_chart`, `connectivity_plus`, `cached_network_image` | Open-source |
| Polish demo (setelah M5) | `flutter_map_animations`, `flutter_animate`, `lottie`, splash & ikon aplikasi | Open-source |
| Kode & build | GitHub repo + GitHub Actions (build APK, cron mingguan agar Supabase tidak ter-pause) | Free tier |
| Pemantauan (opsional) | Sentry paket Developer | Free tier |

Kebutuhan terkait:
- Setiap peta menampilkan "© OpenStreetMap contributors".
- Tidak ada layanan yang meminta kartu kredit; bila diminta saat mendaftar, layanan itu tidak dipakai.
- Repo GitHub **publik**: kunci Supabase dan kata sandi akun demo/admin tidak pernah masuk repo (`--dart-define` lokal,
  file `.gitignore`, GitHub Secrets di Actions).

## 9. Keberhasilan & cara mengukur

| Indikator | Target | Cara cek | Kapan |
|---|---|---|---|
| Alur Darurat 2 HP | 2 latihan penuh berturut-turut tanpa error | Checklist demo manual | Akhir M4, M5, M8 |
| Waktu pesan Darurat (pengguna baru) | ≤ 60 detik | Uji ke 3 teman, stopwatch | Setelah M5 |
| Mitra tanpa bertanya | 3 dari 3 teman berhasil | Uji peran mitra | Setelah M5 |
| Tes RLS/RPC | 100% skenario lulus | `supabase/tests.sql` | Akhir M1, M4, M6 |
| Unit test Dart | Lulus semua | `flutter test` | Setiap milestone |

## 10. Pertanyaan terbuka

| Pertanyaan | Penjawab | Menghambat? |
|---|---|---|
| Tanggal presentasi pasti | Pemilik proyek / dosen | Tidak (milestone memakai asumsi pertengahan Jan) |
| Kata "terenkripsi" di teks persetujuan PDP: dihapus? | Pemilik proyek | Tidak |
| ~~Repo GitHub publik atau privat?~~ **Diputuskan 19 Des: publik**, dibuat di M0 | Pemilik proyek | Selesai |
| Soal kuis mitra perlu ditinjau orang yang paham otomotif | Dosen / guru otomotif | Tidak (Lapis 2) |
| Interval servis di seed (2.000 / 4.000 / 5.000 / 10.000 km) perlu dicek ke buku pedoman | Pemilik proyek | Tidak (Lapis 3) |

## 11. Jadwal

| Milestone | Isi | Target |
|---|---|---|
| M0 | Repo GitHub, fondasi Flutter, tema, widget dasar | 20 Des 2026 |
| M1 | `schema.sql` + `seed.sql` + `tests.sql` | 22 Des |
| M2 | Auth, onboarding, role routing | 24 Des |
| M3 | Darurat sisi pelanggan | 28 Des |
| M4 | Mode mitra + realtime, **demo 2 HP** | 2 Jan 2027 |
| M5 | Lapis 1 lengkap — **titik aman presentasi** | 5 Jan |
| M6 | Lapis 2 | 11 Jan |
| M7 | Lapis 3 (Dealer Resmi dulu) | bila waktu ada |
| M8 | APK release, skrip demo, cek Supabase H-1, rekaman cadangan | H-2 presentasi |

Aturan: M6 tidak dimulai sebelum M5 lolos satu latihan demo. Bila waktu mepet, fitur dipotong dari lapis paling atas.

**Risiko utama:** GPS di dalam ruangan (mitigasi: tombol simulasi + pilih lokasi manual), Supabase ter-pause atau jaringan
tempat presentasi buruk (cek H-1, hotspot cadangan, rekaman video), waktu tidak cukup (lapis + titik aman M5).
