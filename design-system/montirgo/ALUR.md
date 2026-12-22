# MontirGo — Peta Alur (rapi)

Pegangan untuk navigasi dan istilah. Melengkapi [`MASTER.md`](MASTER.md) (tampilan) dan
[`docs/2026-12-17-desain-teknis.md`](../../docs/2026-12-17-desain-teknis.md) (data & logika).
Tujuannya satu: **pengguna selalu tahu di mana ia berada, apa langkah berikutnya, dan cara kembali.**

---

## 1. Tiga pertanyaan yang dijawab Beranda pelanggan

| Pertanyaan pengguna | Jawaban di Beranda |
|---|---|
| "Ada pesanan saya yang sedang jalan?" | **Kartu Pesanan Aktif** paling atas (hanya muncul bila ada): jenis, status, ETA, tombol "Lihat". Ketuk → layar lacak/tiket terkait |
| "Saya butuh apa?" | **Tiga pintu layanan saja**: Darurat (besar, merah) · Servis Berkala · Derek |
| "Kendaraan saya perlu apa?" | Kartu kendaraan utama + baris pengingat terdekat ("Ganti oli di 14.450 km") → Pengingat Servis |

"Cek Aki" **dihapus** dari Beranda: itu paket di dalam Servis Berkala/Darurat, bukan jenis layanan.

## 2. Alur pelanggan

```
Onboarding (3 slide) → Masuk / Daftar (pilih peran) → Izin Lokasi (saat pertama buka peta)
→ Beranda
   ├─ [Kartu Pesanan Aktif] → Lacak Montir (5) / Lacak Derek / Tiket Dealer (44)
   ├─ Darurat (4) → Pilih Tunai/Digital → Mencari (23) ─┬→ Lacak (5) → Selesai: Ulas (6) → Invoice (18)
   │                                                    └→ Tidak Ditemukan (24): coba lagi / panggil derek
   │        └─ (montir menandai butuh derek) → Konfirmasi Derek (28) → Pesan Derek (7)
   ├─ Servis Berkala → 45 Pilih Cara Servis
   │     ├─ "Montir & Bengkel MontirGo" → Booking Servis Berkala (40) → Pilih Mitra (14) → Pilih Tunai/Digital → Pesanan
   │     └─ "Dealer Resmi"             → Pilih Dealer (42) → Booking Dealer (43) → Tiket (44)
   └─ Derek (7) → Pilih Tunai/Digital → Mencari → Lacak → Ulas
Tab: Pesanan (16) · Garasi (22 → Tambah Kendaraan 39, Pengingat 17) · Akun (11 → Pengaturan 21)
```

Aturan alur:
- **Satu pintu untuk servis berkala.** Layar 45 menjelaskan beda dua pilihan dalam satu kalimat masing-masing.
  Bila kendaraan punya jatah servis gratis, kartu "Dealer Resmi" diberi label "Pakai jatah gratis" dan tampil di atas.
- **"Jadwalkan Servis" dari Pengingat (17)** membuka layar 45 dengan paket sudah terpilih.
- **Tidak punya kendaraan?** Form pemesanan menampilkan tombol "Tambah Kendaraan" (39) di tempat, lalu kembali ke form
  dengan isian tetap tersimpan.
- **Kembali tidak pernah menghapus isian** di alur bertahap (40, 43, 4, 7).
- Setelah pesan/booking berhasil, tombol utama adalah **"Lihat Pesanan"**, bukan kembali ke Beranda,
  supaya pengguna langsung melihat statusnya.

## 3. Alur mitra

```
Daftar (pilih Mitra + tipe) → Dokumen (29) → Bukti Keahlian (30) → Kuis (31–33) → Status Pengajuan (34)
   ├─ Perlu Revisi (35) → kembali ke langkah yang ditandai
   └─ Terverifikasi → Beranda Mitra (8)
Selama belum terverifikasi: Beranda Mitra Terkunci (36) → menjelaskan alasan + "Lihat Status" + "Atur Layanan" (41)
Beranda Mitra: toggle Siap Terima Order → kartu order masuk → Order Aktif (9) → (Butuh Derek 19) → Selesai
Tab: Beranda · Order · Pendapatan (10) · Akun (12 → Layanan & Tarif 41, Pengaturan 21)
```

## 4. Istilah (pakai persis seperti ini di UI)

| Dipakai | Jangan dipakai | Catatan |
|---|---|---|
| **Servis Berkala** | Servis Rutin, Booking Servis, Rutin | Label tag di Pesanan juga "Servis Berkala" |
| **Darurat** | Emergency, Panggil Montir Darurat (cukup di judul layar) | |
| **Derek** | Towing | |
| **Dealer Resmi** | Bengkel resmi, Dealer | |
| **Mitra** (umum) / **Montir**, **Bengkel**, **Derek** (spesifik) | Partner | Pelanggan melihat kata spesifik bila tahu jenisnya |
| **Pesanan** (pelanggan) / **Order** (mitra) | Booking (kecuali di alur dealer) | Dealer: "Booking" boleh karena itu istilah dealer |
| **Estimasi** | Perkiraan harga, Kira-kira | Selalu ada kata "Estimasi" sebelum harga yang belum final |

## 5. Status per jenis pesanan (teks + ikon + warna, sama di semua layar)

| Jenis | Urutan status |
|---|---|
| Darurat / Derek | Mencari Mitra → Diterima → Menuju Lokasi → Dikerjakan → Selesai |
| Servis Berkala (montir) | Menunggu Konfirmasi → Terjadwal → Menuju Lokasi → Dikerjakan → Selesai |
| Dealer Resmi | Dikonfirmasi → Kendaraan Diterima → Dikerjakan → Selesai |
| Semua | bisa berakhir **Dibatalkan** (dengan alasan) |

Kartu di Pesanan (16) selalu memuat: tag jenis, status saat ini, kendaraan, tanggal, satu tombol aksi sesuai status
("Lacak", "Lihat Tiket", "Bayar", "Beri Ulasan", "Pesan Lagi").

## 6. Bantuan memahami aplikasi (tanpa tur panjang)

- Onboarding tetap 3 slide; tidak ada tur tambahan.
- **State kosong mengajari**: Garasi kosong → "Tambahkan kendaraan supaya montir tahu motormu"; Pesanan kosong →
  "Belum ada pesanan. Mogok? Tekan Darurat di Beranda."
- Setiap pilihan yang mungkin membingungkan punya **satu kalimat penjelas** di bawahnya (layar 45, Datang ke
  Dealer vs Servis ke Rumah, Tunai vs Digital).
- Istilah teknis kendaraan di chip kendala memakai bahasa awam ("Mesin mati", "Ban bocor"), bukan kode.
