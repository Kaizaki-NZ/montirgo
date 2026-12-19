# Riset: Persyaratan Pendaftaran Mitra MontirGo (Montir Keliling, Bengkel UMKM, Jasa Derek)

Tanggal riset: 17 Desember 2026
Konteks: proyek mata kuliah Pemrograman Mobile, Flutter + Supabase free tier (tanpa layanan berbayar).

Cara membaca dokumen ini:
- Setiap klaim faktual diberi tautan sumber.
- **[Primer]** artinya sumbernya pemilik informasi (situs resmi perusahaan, JDIH/regulasi pemerintah, OSS, dokumentasi resmi).
- **[Sekunder]** artinya berita, blog, atau agregator yang mengutip pihak lain.
- **belum terverifikasi** artinya klaim itu tidak bisa saya konfirmasi dari sumber primer.

---

## Ringkasan temuan

1. Tidak ada platform Indonesia yang saya temukan mempublikasikan syarat resmi pendaftaran mitra **montir/bengkel/derek**. Otoklix hanya disebut "mengkurasi" bengkel mitra, tanpa kriteria yang dipublikasikan ([SWA, Sekunder](https://swa.co.id/read/330045/martin-reyhan-dkk-lewat-otoklix-hubungkan-bengkel-dengan-pelanggan)).
2. Acuan alur onboarding yang paling jelas dan resmi di Indonesia datang dari platform transportasi. Grab meminta KTP, SIM sesuai kendaraan, SKCK, STNK, dan rekening bank, lalu pelatihan online, verifikasi (GrabBike: verifikasi fisik di kantor), dan e-signature ([Grab, Primer](https://www.grab.com/id/driver/transport/)). Gojek GoCar meminta e-KTP, SIM, STNK, dan SKCK yang dilegalisir ([Gojek Help, Primer](https://www.gojek.com/help/mitra/bergabung-menjadi-mitra-go-car)).
3. Platform mekanik internasional menyaring keahlian dengan **pengalaman kerja minimum + sertifikasi + wawancara + background check**. Wrench mewajibkan sertifikasi ASE dan pengalaman minimal 5 tahun ([Wrench, Primer](https://wrench.com/blog/why-do-we-require-an-ase-certification/)).
4. SKKNI yang berlaku: **Kepmenaker No. 97 Tahun 2018** untuk kendaraan ringan roda 4 ([JDIH Kemnaker, Primer](https://jdih.kemnaker.go.id/peraturan/detail/1748/keputusan-menteri-ketenagakerjaan-nomor-97-tahun-2018)) dan **Kepmenaker No. 147 Tahun 2019** untuk teknik sepeda motor ([JDIH Kemnaker, Primer](https://jdih.kemnaker.go.id/peraturan/detail/2845/keputusan-menaker-nomor-147-tahun-2019)). Keduanya berstatus "Berlaku".
5. Sertifikat kompetensi BNSP jarang dimiliki pekerja. Menurut pemberitaan, hanya sekitar 5 juta dari kurang lebih 153 juta tenaga kerja yang tersertifikasi ([detik, Sekunder](https://finance.detik.com/berita-ekonomi-bisnis/d-7992490/banyak-orang-ri-yang-belum-punya-sertifikasi-kerja)). Sekitar 57,8% pekerja Indonesia bekerja di sektor informal ([DPR Info Singkat, Sekunder](https://berkas.dpr.go.id/pusaka/files/info_singkat/Info%20Singkat-XVII-22-II-P3DI-November-2025-209.pdf)). Karena itu BNSP **tidak layak dijadikan syarat wajib**.
6. KBLI yang benar: **45201 Reparasi Mobil** (di KBLI 2025 menjadi **95311**) dan **45407 Reparasi dan Perawatan Sepeda Motor** (di KBLI 2025 menjadi **95320**) ([OSS 45201](https://oss.go.id/en/kbli/detail/afd2bbcb-f44f-4759-b5b3-3d43dfbff8b1), [OSS 45407](https://oss.go.id/en/kbli/detail/6cb707c4-466d-41dc-bf83-a357acab5f83), Primer). **45405 bukan kode reparasi motor**; itu kode perdagangan besar suku cadang sepeda motor ([ringkasan pencarian dari halaman OSS, belum saya buka langsung](https://oss.go.id/en/kbli/detail/8b81d5e8-d742-4990-a970-395e4cc324a7)).
7. SIM: C untuk sepeda motor, A untuk mobil sampai 3.500 kg, B I untuk di atas 3.500 kg, dan B II untuk kendaraan penarik/gandengan ([UU 22/2009 Pasal 80, JDIH Kemenkeu, Primer](https://jdih.kemenkeu.go.id/fulltext/2009/22TAHUN2009UU.htm)). Mobil barang (termasuk truk derek) wajib uji berkala (KIR) menurut Pasal 53.
8. UU PDP (UU 27/2022) mewajibkan dasar pemrosesan atau persetujuan eksplisit yang tertulis atau terekam, pemrosesan yang terbatas dan spesifik, keamanan data, penghapusan saat data tidak lagi diperlukan, dan notifikasi kebocoran dalam 3 x 24 jam ([Wikisource teks UU, Sekunder-salinan](https://id.wikisource.org/wiki/Undang-Undang_Republik_Indonesia_Nomor_27_Tahun_2022); salinan resmi: [JDIH Kemenkeu PDF](https://jdih.kemenkeu.go.id/download/46c17b53-4a45-411c-9b76-c6799e5769fc/UU_Nomor_27_Tahun_2022%20Perlindungan%20Data%20Pribadi.pdf)). **Catatan kejahatan (isi SKCK) termasuk data pribadi spesifik** (Pasal 4).

---

## 1. Cara platform pembanding melakukan onboarding mitra

### 1.1 Platform otomotif Indonesia

| Platform | Yang ditemukan | Status sumber |
|---|---|---|
| **Otoklix** (marketplace bengkel mobil) | Bengkel mitra "dikurasi" sebelum masuk aplikasi. Sebagian diposisikan sebagai "powered/official store", dan Otoklix membantu meningkatkan kualitas bengkel ([SWA](https://swa.co.id/read/330045/martin-reyhan-dkk-lewat-otoklix-hubungkan-bengkel-dengan-pelanggan)). Halaman resmi [otoklix.com/bengkel](https://otoklix.com/bengkel) hanya berisi daftar bengkel, tanpa syarat pendaftaran. | Sekunder. **Syarat resmi mitra Otoklix belum terverifikasi.** |
| **AHASS / Honda (servis kunjungan)** | Layanan kunjungan menangani servis ringan di lokasi pelanggan, sedangkan servis berat dibawa ke bengkel AHASS ([Gridoto/Otomotifnet](https://otomotifnet.gridoto.com/read/231118728/wahana-mobile-service-servis-motor-bisa-dilakukan-di-rumah)). Montir kunjungan adalah karyawan jaringan resmi, bukan mitra lepas. Perwakilan Wahana menyebut mekanik, layanan, dan suku cadang kunjungan setara dengan AHASS reguler ([Gridoto](https://www.gridoto.com/read/223939383/bisa-sambil-ngopi-di-rumah-ini-cara-booking-layanan-home-service-motor-honda)). | Sekunder. **Syarat rekrutmen mekanik AHASS belum terverifikasi.** |
| **Auto2000 (servis panggilan Toyota)** | Menyebut montir "terlatih dan profesional", juga montir internal ([Auto2000](https://auto2000.co.id/berita-dan-tips/montir-terdekat)). | Primer (halaman milik Auto2000), tetapi tidak memuat syarat rekrutmen. |
| **Aplikasi montir panggilan / derek online** | Pencarian tidak menemukan halaman "daftar mitra" resmi yang memuat syarat untuk montir lepas atau operator derek. | **Belum terverifikasi.** Kesimpulan: belum ada standar industri publik di Indonesia, jadi MontirGo perlu merancang sendiri. |
| **Program sertifikasi dari industri** | Federal Oil bekerja sama dengan BNSP mensertifikasi ratusan mekanik terpilih lewat kontes dan pelatihan ([Oto.com](https://www.oto.com/berita-motor/federal-oil-gelar-kontes-dan-serahkan-sertifikasi-bnsp-ke-ratusan-mekanik)). Artinya, sertifikasi biasanya didapat montir lewat program sponsor, bukan inisiatif pribadi. | Sekunder. |

### 1.2 Acuan alur verifikasi identitas dan kendaraan (Grab, Gojek)

- **Grab** [Primer] ([grab.com/id/driver/transport](https://www.grab.com/id/driver/transport/)):
  - Syarat: WNI berusia 18–60 tahun, punya pengalaman mengemudi, dan kendaraan maksimal berusia 8 tahun.
  - Dokumen: KTP asli, SIM A/B/D1 (mobil) atau C/D (motor), SKCK, STNK, dan rekening bank.
  - Alur: isi formulir di aplikasi, ikuti pelatihan online sambil data diverifikasi, (GrabBike) verifikasi fisik di kantor Grab, lalu e-signature dan perjalanan pertama.
- **Gojek GoCar** [Primer] ([gojek.com/help](https://www.gojek.com/help/mitra/bergabung-menjadi-mitra-go-car)):
  - Syarat: usia 17–65 tahun, mobil minimal 1000 cc dan keluaran 2010 ke atas.
  - Dokumen: e-KTP atau resi KTP yang dilegalisir, KK bila perlu, SIM A/B1/D2/A Umum, STNK aktif maksimal 8 tahun dengan pajak aktif, dan SKCK yang dilegalisir.
  - Pendaftaran lewat tautan resmi. Pemberitaan menyebut verifikasi butuh sekitar lima hari kerja, disertai pelatihan dan ujian tertulis ([detik, Sekunder](https://finance.detik.com/berita-ekonomi-bisnis/d-6166618/syarat-dan-cara-daftar-driver-gojek-2022-untuk-mitra-pengemudi-motor)). Detail ujian **belum terverifikasi** dari sumber primer.

Pola yang bisa ditiru MontirGo: **unggah dokumen, pelatihan/ujian online, verifikasi manual (admin), persetujuan perjanjian, baru boleh aktif.**

### 1.3 Referensi internasional: cara memverifikasi keahlian mekanik

| Platform | Syarat / metode | Sumber |
|---|---|---|
| **Wrench** (AS) | Semua mobile mechanic wajib bersertifikat ASE dan berpengalaman minimal 5 tahun. Sertifikasi ASE sendiri mensyaratkan lulus ujian tertulis dan 2 tahun pengalaman kerja (atau 1 tahun ditambah gelar 2 tahun). | [wrench.com, Primer](https://wrench.com/blog/why-do-we-require-an-ase-certification/) |
| **Wrench, lowongan kontraktor** | Background check, transportasi yang andal, dan peralatan sendiri. | [Paylocity, Primer (lowongan resmi)](https://recruiting.paylocity.com/recruiting/jobs/details/4357470) (isi diambil dari ringkasan pencarian, halaman tidak saya buka langsung, **belum terverifikasi penuh**) |
| **YourMechanic** (AS) | Tim rekrutmen mewawancarai kandidat yang memenuhi standar minimum, lalu menjalankan background check (sekitar 1 minggu). Lowongan pihak ketiga menyebut pengalaman profesional 5 tahun, SIM valid, catatan bersih, kendaraan, dan set perkakas dasar. | [Blog YourMechanic](https://www.yourmechanic.com/blog/the-mechanic-hiring-process-by-dora-gyulai) (halaman menolak diakses otomatis (403), isi dari ringkasan pencarian, **belum terverifikasi**); [lowongan](https://yourmechanic.theresumator.com/apply/h77OXI/EARN-UP-TO-1500WEEK-FIX-CARS-AS-A-MOBILE-MECHANIC) |
| **Uber** (acuan background check) | Verifikasi identitas dengan ID pemerintah dan foto langsung, pemeriksaan catatan mengemudi (MVR), lalu cek kriminal oleh pihak ketiga, pemantauan berkelanjutan, dan **selfie ID check berkala** yang dicocokkan dengan ID di file. | [uber.com, Primer](https://www.uber.com/us/en/ride/safety/driver-screening/) |

Pelajaran: platform luar mengandalkan **sertifikasi nasional (ASE)** karena sertifikasi itu umum di sana. Indonesia belum punya padanan yang luas dimiliki (lihat bagian 2), jadi MontirGo perlu **uji pengetahuan + bukti kerja + wawancara/video** sebagai penggantinya.

---

## 2. Sertifikasi kompetensi otomotif di Indonesia

### 2.1 SKKNI otomotif yang berlaku

| Regulasi | Ruang lingkup | Status | Sumber |
|---|---|---|---|
| **Kepmenaker No. 97 Tahun 2018** (ditetapkan 25 Mei 2018) | SKKNI Kategori Perdagangan Besar dan Eceran; Reparasi dan Perawatan Mobil dan Sepeda Motor, Bidang Otomotif Sub Bidang **Kendaraan Ringan Roda 4** | Berlaku | [JDIH Kemnaker, Primer](https://jdih.kemnaker.go.id/peraturan/detail/1748/keputusan-menteri-ketenagakerjaan-nomor-97-tahun-2018) |
| **Kepmenaker No. 147 Tahun 2019** (ditetapkan 17 Juli 2019) | SKKNI Bidang **Teknik Sepeda Motor** | Berlaku | [JDIH Kemnaker, Primer](https://jdih.kemnaker.go.id/peraturan/detail/2845/keputusan-menaker-nomor-147-tahun-2019) |
| Kepmenaker No. 116 Tahun 2004 | SKKNI sektor otomotif sub sektor kendaraan ringan (lama) | **Tidak berlaku** | [JDIH Kemnaker, Primer](https://jdih.kemnaker.go.id/peraturan/detail/641/keputusan-menteri-ketenagakerjaan-nomor-116-tahun-2004) |
| Kepmenaker No. 95 Tahun 2005 | SKKNI sektor otomotif sub sektor sepeda motor (lama) | Status **belum terverifikasi**; kemungkinan digantikan 147/2019 | [JDIH Kemnaker](https://jdih.kemnaker.go.id/peraturan/detail/652/keputusan-menakertrans-nomor-95-tahun-2005) |

KKNI: Permenperin No. 34 Tahun 2020 disebut mengatur KKNI subsektor perawatan dan perbaikan otomotif ([peraturan.bpk.go.id](https://peraturan.bpk.go.id/Download/160030/Permenperin_No._34_Tahun_2020_1.pdf)). Isi PDF tidak bisa saya baca, jadi judul persis dan jenjangnya **belum terverifikasi**. Sebuah dokumen lisensi LSP-P1 SMK mencantumkan skema **KKNI Level II** untuk Teknik Kendaraan Ringan dan Teknik dan Bisnis Sepeda Motor ([SK Lisensi LSP SMKN 1 Tengaran, Sekunder](https://lsp.smkn1tengaran.sch.id/web/assets/docs/SK%20Lisensi%202021_watermark.pdf)).

### 2.2 LSP dan skema sertifikasi

- Sebuah jurnal UNY mencatat tiga LSP-P3 bidang teknisi otomotif berlisensi BNSP: LSP Teknisi Otomotif Indonesia (LSP-TO), LSP Teknisi Otomotif Profesional Indonesia (LSP-TOP), dan LSP Otomotif Indonesia. Jurnal yang sama mencatat skema servis 5.000 km sepeda motor, servis 10.000 km kendaraan ringan konvensional, dan servis 10.000 km kendaraan ringan injeksi ([Jurnal UNY, Sekunder akademik, data 2017–2018](https://journal.uny.ac.id/index.php/jpvo/article/download/24167/12333)). Daftar LSP dan skema terkini **belum terverifikasi** dari bnsp.go.id.
- Pada sampel 198 peserta uji kompetensi, sekitar 25–38% dinyatakan "belum kompeten" tergantung skema ([Jurnal UNY](https://journal.uny.ac.id/index.php/jpvo/article/download/24167/12333)). Ini menunjukkan uji kompetensi formal memang menyaring.

### 2.3 Bukti vokasi lain

| Bukti | Keterangan | Sumber |
|---|---|---|
| **Ijazah SMK Teknik Otomotif** | Spektrum Keahlian SMK (Kepmendikbudristek No. 244/M/2024) mencantumkan 2.2 Teknik Otomotif dengan konsentrasi 2.2.1 Teknik Kendaraan Ringan dan 2.2.2 Teknik Sepeda Motor. Istilah lama "Teknik dan Bisnis Sepeda Motor (TBSM)" masih dipakai di data BPS. | [Kepmendikbudristek 244/M/2024, Primer](https://kurikulum.kemdikbud.go.id/file/1718354948_manage_file.pdf) (isi tabel dari ringkasan pencarian, kode belum saya cek manual) |
| **Sertifikat pelatihan BLK / BBPLK** | BLK menyelenggarakan Pelatihan Berbasis Kompetensi (PBK) otomotif, misalnya BBPLK Bandung bersama Mitsubishi dan Yamaha. Dasar PBK ada di Permenaker 11/2013. | [NU Online](https://nu.or.id/nasional/tingkatkan-kemampuan-sdm-bidang-otomotif-pelatihan-bbplk-bandung-gandeng-mitsubishi-B6M5E), [Bisnis](https://kabar24.bisnis.com/read/20190616/15/934180/balai-latihan-kerja-gandeng-mitsubishi) (Sekunder); [Permenaker 11/2013, Primer](https://peraturan.bpk.go.id/Download/138280/Kemnaker%20No.%2011%20Tahun%202013.pdf) |
| **Sertifikat pabrikan (AHM, Toyota, Yamaha, dll.)** | Umumnya dimiliki mekanik yang pernah bekerja di bengkel resmi (AHASS, Auto2000, dll.). | **Belum terverifikasi** dari sumber primer pabrikan |

### 2.4 Mana yang realistis dimiliki montir informal?

- Pekerja informal sekitar **57,80%** dari penduduk bekerja (Agustus 2025) ([DPR Info Singkat](https://berkas.dpr.go.id/pusaka/files/info_singkat/Info%20Singkat-XVII-22-II-P3DI-November-2025-209.pdf), [Kontan](https://nasional.kontan.co.id/news/pekerja-informal-masih-mendominasi-pasar-kerja-ri-capai-5793), Sekunder; publikasi primer BPS: [Keadaan Pekerja di Indonesia Agustus 2025](https://www.bps.go.id/assets/publication/2025/12/23/5fe58c9723acafc73fb95bff/keadaan-pekerja-di-indonesia-agustus-2025.html), isinya tidak bisa saya baca otomatis).
- Pekerja tersertifikasi BNSP sekitar 5 juta dari kurang lebih 153 juta tenaga kerja, dan Kepala BNSP menyebut belum banyak perusahaan yang mewajibkan sertifikasi ([detik, Sekunder](https://finance.detik.com/berita-ekonomi-bisnis/d-7992490/banyak-orang-ri-yang-belum-punya-sertifikasi-kerja)). Proporsi khusus mekanik otomotif **belum terverifikasi**.
- Kesimpulan (inferensi): montir informal paling mungkin punya **KTP, SIM C/A, pengalaman kerja (ikut bengkel), dan foto hasil kerja**. Sebagian punya **ijazah SMK otomotif** atau **sertifikat BLK**. **Sertifikat BNSP dan sertifikat pabrikan jarang.** Karena itu sertifikat sebaiknya menjadi **nilai tambah (badge)**, bukan syarat wajib.

---

## 3. Dokumen legal/administratif

### 3.1 Identitas dan SIM

- **KTP-el/NIK**: dokumen identitas dasar yang diminta semua platform acuan ([Grab](https://www.grab.com/id/driver/transport/), [Gojek](https://www.gojek.com/help/mitra/bergabung-menjadi-mitra-go-car), Primer).
- **SIM** ([UU 22/2009, JDIH Kemenkeu, Primer](https://jdih.kemenkeu.go.id/fulltext/2009/22TAHUN2009UU.htm)):
  - Pasal 77 ayat (1): setiap pengemudi kendaraan bermotor di jalan wajib memiliki SIM. Ayat (2) membaginya menjadi SIM perseorangan dan SIM umum.
  - Pasal 80 (perseorangan):
    - **A** untuk mobil penumpang/barang perseorangan dengan JBB sampai 3.500 kg.
    - **B I** untuk mobil dengan JBB di atas 3.500 kg.
    - **B II** untuk alat berat, kendaraan penarik, atau kendaraan dengan kereta tempelan/gandengan di atas 1.000 kg.
    - **C** untuk sepeda motor.
    - **D** untuk kendaraan khusus penyandang disabilitas.
  - Pasal 82 (umum): A Umum, B I Umum, dan B II Umum untuk kendaraan bermotor umum dan barang.
  - Rincian batas berat diambil dari [pasal.id (Sekunder)](https://pasal.id/peraturan/uu/uu-no-22-tahun-2009/pasal-80), yang memuat teks asli sebelum perubahan UU Cipta Kerja.
- Implikasi untuk MontirGo:
  - **Montir keliling bermotor**: SIM C.
  - **Montir keliling bermobil**: SIM A.
  - **Derek**: SIM sesuai JBB kendaraan derek (A untuk derek ringan sampai 3.500 kg, B I di atasnya, B II bila menarik gandengan/kereta tempelan). Apakah operator derek komersial **wajib SIM Umum** bergantung pada status kendaraan (umum atau perseorangan); ini **belum terverifikasi**.

### 3.2 Kendaraan: STNK dan KIR

- Saat pemeriksaan, pengemudi wajib menunjukkan STNK, SIM, dan bukti lulus uji berkala ([UU 22/2009 Pasal 106 ayat (5)](https://jdih.kemenkeu.go.id/fulltext/2009/22TAHUN2009UU.htm)).
- **Uji berkala (KIR)** wajib untuk mobil penumpang umum, bus, **mobil barang**, kereta gandengan, dan kereta tempelan ([UU 22/2009 Pasal 53 ayat (1)](https://jdih.kemenkeu.go.id/fulltext/2009/22TAHUN2009UU.htm)). Truk derek adalah mobil barang, jadi **bukti KIR relevan dan sebaiknya wajib untuk Jasa Derek** (inferensi dari teks pasal).

### 3.3 Legalitas usaha: NIB dan KBLI

| KBLI 2020 | Judul | KBLI 2025 | Sumber |
|---|---|---|---|
| **45201** | Reparasi Mobil (mekanik, kelistrikan, injeksi, servis rutin, bodi, ban, dll.) | **95311** (konversi 1:1) | [OSS 45201](https://oss.go.id/en/kbli/detail/afd2bbcb-f44f-4759-b5b3-3d43dfbff8b1), [OSS 95311](https://oss.go.id/en/kbli/detail/0297c43a-e963-5bd8-8758-65e72c94c931), Primer |
| **45407** | Reparasi dan Perawatan Sepeda Motor (termasuk cuci motor) | **95320** (konversi 1:1) | [OSS 45407](https://oss.go.id/en/kbli/detail/6cb707c4-466d-41dc-bf83-a357acab5f83), [OSS 95320](https://oss.go.id/en/kbli/detail/53113909-a72a-5f92-a6af-79ff30d9ba61), Primer |
| 45405 | **Bukan reparasi.** Ini kode perdagangan besar suku cadang & aksesori sepeda motor (di KBLI 2025 menjadi 46633). | | Dari ringkasan pencarian atas halaman OSS; **belum saya buka langsung** |
| 52219 | Aktivitas Penunjang Angkutan Darat Lainnya, termasuk **bantuan derek** | (judul KBLI 2025: Aktivitas Jasa Terkait Transportasi Darat Lainnya) | [Direktori KBLI Unpad, Sekunder](https://dpb.unpad.ac.id/kbli2025/52219/). Entri OSS untuk 52219 **belum terverifikasi** |

- OSS mulai menerapkan KBLI 2025 untuk pengajuan baru sejak 16 Juni 2026, sedangkan entitas lama tetap memakai kode 2020 ([kbli.co.id, Sekunder](https://kbli.co.id/45201)). **Belum terverifikasi** dari OSS.
- Untuk usaha mikro dan kecil berisiko rendah, NIB berlaku sebagai perizinan berusaha tunggal ([Hukumonline](https://www.hukumonline.com/klinik/a/adakah-sanksi-tidak-punya-nib-lt650be1432ba5c), Sekunder, merujuk PP 5/2021). Halaman OSS menyebut PP 28 (5 Oktober 2025) sebagai acuan transisi ([OSS](https://oss.go.id/en/kbli/detail/6cb707c4-466d-41dc-bf83-a357acab5f83)), jadi PP 5/2021 tampaknya sudah digantikan. **Tingkat risiko 45201/45407 belum terverifikasi.**
- Pendaftaran NIB di OSS gratis dan bisa online, sehingga realistis diminta dari **bengkel UMKM** yang punya tempat tetap. Untuk **montir keliling perorangan**, NIB sebaiknya **opsional**.

### 3.4 SKCK

- SKCK diminta Grab dan Gojek ([Grab](https://www.grab.com/id/driver/transport/), [Gojek](https://www.gojek.com/help/mitra/bergabung-menjadi-mitra-go-car), Primer).
- Portal skck.polri.go.id dinonaktifkan sejak 20 Maret 2023, dan pengajuan online kini lewat Polri SuperApp, lalu pengambilan di kantor polisi dengan sidik jari ([Kompas TV, Sekunder](https://www.kompas.tv/nasional/426558/cara-pembuatan-skck-terbaru-secara-online-dan-offline-cek-syaratnya)).
- **Catatan PDP:** isi SKCK adalah "catatan kejahatan", yang termasuk **data pribadi spesifik** (UU 27/2022 Pasal 4). Menyimpannya menambah kewajiban dan risiko, jadi di MontirGo sebaiknya **opsional/disarankan**. Admin cukup melihat lalu mencatat "SKCK diperiksa: ya/tidak", tanpa menyimpan berkasnya permanen.

### 3.5 NPWP

- Sejak 1 Januari 2024, NIK berfungsi sebagai NPWP orang pribadi penduduk (PMK 112/PMK.03/2022) ([DJP FAQ NIK-NPWP, Primer](https://www.pajak.go.id/system/files/2023-12/FAQ%20Terkait%20NIK-NPWP_0.pdf); [DJP siaran pers, Primer](https://www.pajak.go.id/sites/default/files/2022-07/SP-43%202022%20NPWP%20Format%20Baru%20PMK%20112%202022.pdf)).
- Implikasi: MontirGo **tidak perlu meminta NPWP terpisah**. Untuk proyek mahasiswa tanpa pembayaran nyata, NPWP **tidak relevan** (opsional).

### 3.6 Ringkasan wajib vs opsional (realistis untuk montir informal)

| Dokumen | Montir Keliling | Bengkel UMKM | Jasa Derek |
|---|---|---|---|
| KTP-el (foto) + selfie memegang KTP | WAJIB | WAJIB (pemilik/penanggung jawab) | WAJIB |
| SIM | WAJIB (C atau A sesuai kendaraan kerja) | OPSIONAL (tidak ada mobilitas) | WAJIB (golongan sesuai JBB truk derek) |
| STNK kendaraan kerja | WAJIB | Tidak perlu | WAJIB |
| Bukti KIR/uji berkala truk derek | – | – | WAJIB |
| NIB (OSS) | OPSIONAL | DISARANKAN (jadi badge "Terverifikasi Usaha"); opsional pada MVP | OPSIONAL (DISARANKAN jika badan usaha) |
| SKCK | OPSIONAL (badge) | OPSIONAL | DISARANKAN (karena menangani kendaraan pelanggan) |
| Sertifikat BNSP / pabrikan / BLK / ijazah SMK Otomotif | OPSIONAL (badge, mempercepat review) | OPSIONAL | OPSIONAL |
| NPWP | Tidak perlu (NIK = NPWP) | Tidak perlu | Tidak perlu |

---

## 4. Metode verifikasi keahlian yang praktis

| Metode | Dipakai oleh | Kelebihan / kekurangan | Cocok di MontirGo? |
|---|---|---|---|
| Ujian pengetahuan online | Gojek (ujian tertulis setelah verifikasi, [detik, Sekunder](https://finance.detik.com/berita-ekonomi-bisnis/d-6166618/syarat-dan-cara-daftar-driver-gojek-2022-untuk-mitra-pengemudi-motor)); ASE memakai ujian tertulis ([Wrench](https://wrench.com/blog/why-do-we-require-an-ase-certification/)) | Murah dan otomatis. Bisa dicontek, jadi perlu bank soal acak dan batas waktu. | Ya (Tahap 3) |
| Pelatihan online sebelum aktif | Grab ([Primer](https://www.grab.com/id/driver/transport/)) | Menyamakan standar layanan | Ya (modul singkat SOP & keselamatan) |
| Bukti kerja (foto/video) | Belum ditemukan sumber primer platform | Menunjukkan keahlian nyata. Bisa memakai foto orang lain, jadi minta foto dengan kertas bertulis kode unik. | Ya (Tahap 2) |
| Wawancara | YourMechanic ([ringkasan, belum terverifikasi](https://www.yourmechanic.com/blog/the-mechanic-hiring-process-by-dora-gyulai)) | Paling meyakinkan tetapi butuh waktu admin | Ya, lewat video call WhatsApp/Meet (gratis), opsional atau untuk kasus ragu |
| Pengalaman minimum | Wrench 5 tahun ([Primer](https://wrench.com/blog/why-do-we-require-an-ase-certification/)) | Mudah dideklarasikan, sulit dibuktikan | Ya, sebagai deklarasi + referensi bengkel tempat kerja |
| Verifikasi fisik | GrabBike ([Primer](https://www.grab.com/id/driver/transport/)) | Kuat tetapi mahal | Tidak untuk MVP. Ganti dengan video call. |
| Checklist alat | Wrench meminta peralatan sendiri ([lowongan](https://recruiting.paylocity.com/recruiting/jobs/details/4357470), belum terverifikasi penuh) | Memastikan montir keliling siap bekerja | Ya (foto toolkit) |
| Background check berkelanjutan & selfie ID berkala | Uber ([Primer](https://www.uber.com/us/en/ride/safety/driver-screening/)) | Mencegah akun dipinjamkan ke orang lain | Selfie saat "go online" pertama tiap hari (opsional, cukup dicek manual) |
| Masa percobaan & ambang rating | Pola umum platform. **Belum ditemukan sumber primer** yang menyebut angka spesifik. | Kontrol mutu setelah aktif | Ya (Tahap 5); angka adalah desain sendiri |

---

## 5. Batasan privasi: UU No. 27 Tahun 2022 (PDP)

Teks: salinan resmi [JDIH Kemenkeu (PDF)](https://jdih.kemenkeu.go.id/download/46c17b53-4a45-411c-9b76-c6799e5769fc/UU_Nomor_27_Tahun_2022%20Perlindungan%20Data%20Pribadi.pdf) dan record [JDIH Komdigi](https://jdih.komdigi.go.id/produk_hukum/view/id/832/t/undangundang%25) (diundangkan 17 Oktober 2022). Kutipan pasal di bawah saya baca dari [Wikisource](https://id.wikisource.org/wiki/Undang-Undang_Republik_Indonesia_Nomor_27_Tahun_2022). Mahkamah Konstitusi sudah menguji sebagian pasal (Putusan 151/PUU-XXII/2024, [Anotasi MK](https://s.mkri.id/public/content/infoumum/undang/pdf/Anotasi_151_UU%20No.%2027%20thn%202022%20PDP%20-hype.pdf)), dan dampaknya pada pasal di bawah **belum terverifikasi**.

| Pasal | Isi (diringkas) | Implikasi untuk MontirGo |
|---|---|---|
| Pasal 4 | Data **spesifik**: kesehatan, biometrik, genetika, **catatan kejahatan**, data anak, keuangan pribadi. Data **umum**: nama lengkap, jenis kelamin, kewarganegaraan, agama, status perkawinan, dan data yang dikombinasikan untuk mengidentifikasi seseorang. | Hindari menyimpan SKCK. Foto wajah untuk *pencocokan otomatis* bisa tergolong biometrik, jadi lakukan pencocokan **manual oleh admin** dan jangan simpan template wajah. (Klasifikasi foto selfie sebagai biometrik adalah interpretasi, **belum terverifikasi**.) |
| Pasal 20 | Pengendali wajib punya dasar pemrosesan, salah satunya persetujuan eksplisit yang sah untuk tujuan tertentu. | Checkbox persetujuan yang eksplisit dan tidak dicentang otomatis. |
| Pasal 22 | Persetujuan harus tertulis atau terekam. Persetujuan yang tidak memenuhi syarat batal demi hukum. | Simpan `consent_at`, `consent_version`, dan teks persetujuan. |
| Pasal 27–28 | Pemrosesan dilakukan terbatas, spesifik, sah, transparan, dan sesuai tujuan. | Minta hanya dokumen yang benar-benar dipakai untuk verifikasi. |
| Pasal 35, 39 | Pengendali wajib menjaga keamanan dan mencegah akses tidak sah. | Bucket privat, RLS, signed URL berumur pendek. |
| Pasal 43–44 | Data wajib dihapus bila tidak lagi diperlukan atau atas permintaan subjek, dan dimusnahkan setelah masa retensi habis. | Hapus dokumen setelah penolakan atau setelah verifikasi selesai. Sediakan tombol "hapus akun & data". |
| Pasal 46 | Kegagalan pelindungan wajib diberitahukan secara tertulis paling lambat 3 x 24 jam. | Cantumkan prosedur insiden di dokumen proyek. |
| Pasal 74 | Masa penyesuaian 2 tahun sejak diundangkan, sehingga berakhir sekitar 17 Oktober 2024. | Per Desember 2026 kewajiban sudah berlaku penuh. |

---

## 6. REKOMENDASI untuk MontirGo

### 6.1 Prinsip desain

1. **Inklusif tetapi tersaring.** BNSP tidak diwajibkan karena sertifikasi masih jarang (lihat 2.4). Keahlian dibuktikan dengan **kuis + bukti kerja + review admin + masa percobaan**.
2. **Data minimal.** Hanya dokumen yang dipakai untuk keputusan verifikasi. Data spesifik (SKCK) tidak disimpan permanen.
3. **Gratis.** Semua pengecekan dilakukan manual oleh admin atau dengan logika SQL/RLS di Supabase, tanpa API KYC berbayar.
4. **Ditegakkan di database.** Aturan "belum terverifikasi tidak bisa online" dipasang di RLS/trigger, bukan hanya disembunyikan di UI Flutter.

### 6.2 Alur verifikasi bertahap

```
[Daftar akun] -> Tahap 1 Data diri & dokumen -> Tahap 2 Bukti keahlian -> Tahap 3 Kuis
      -> status = 'pending_verification' -> Tahap 4 Review admin
            -> 'rejected' (alasan + dokumen dihapus, boleh daftar ulang setelah 7 hari)
            -> 'verified' -> Tahap 5 Masa percobaan ('probation') -> 'active'
```

Status (`verification_status`): `draft`, `pending_verification`, `needs_revision`, `verified`, `rejected`, `suspended`. Status probation disimpan sebagai flag terpisah (`is_probation`) agar enum sederhana.

**Tahap 1: Data diri & dokumen (semua tipe)**
- Nama sesuai KTP, nomor HP (tidak diverifikasi OTP SMS karena di luar free tier; email sudah diverifikasi lewat Supabase Auth, nomor HP dicek admin saat review/video call), kota/area layanan, dan tipe mitra.
- Foto KTP + selfie memegang KTP (WAJIB). **NIK tidak disimpan sebagai teks utuh.** Simpan hanya `nik_last4` untuk tampilan tersamar `**** **** **** 1234`.
- Dokumen sesuai tabel 3.6.
- Checkbox persetujuan PDP (lihat 6.6).

**Tahap 2: Bukti keahlian (per tipe)**

| Montir Keliling | Bengkel UMKM | Jasa Derek |
|---|---|---|
| WAJIB: pilih spesialisasi (motor/mobil/keduanya) dan lama pengalaman | WAJIB: foto tampak depan bengkel + papan nama, foto area kerja | WAJIB: foto truk derek tampak samping dengan pelat terlihat, foto peralatan (sling, winch/flatbed) |
| WAJIB: 3 foto hasil/proses kerja, salah satunya memuat kertas bertulis **kode unik** dari aplikasi (anti foto comotan) | WAJIB: alamat + titik GPS (pin peta), jam buka, layanan yang tersedia | WAJIB: STNK + bukti KIR truk derek |
| WAJIB: foto toolkit dasar (kunci ring/pas, obeng, kunci busi, tang, multimeter/tespen, pompa/kompresor portabel) | WAJIB: minimal 1 mekanik terdaftar (nama + lama pengalaman) | WAJIB: jenis derek (towing/flatbed), kapasitas, area operasi |
| OPSIONAL: referensi (nama & no. HP bengkel tempat pernah bekerja), sertifikat BNSP/BLK/pabrikan, ijazah SMK TKR/TSM | OPSIONAL: NIB + KBLI 45201/95311 atau 45407/95320, foto sertifikat mekanik | OPSIONAL: NIB (KBLI 52219, **belum terverifikasi** di OSS), SKCK pengemudi |
| OPSIONAL: video pendek 30–60 detik menjelaskan satu pekerjaan (mis. ganti kampas rem) | OPSIONAL: tautan Google Maps bengkel | |

**Tahap 3: Uji pengetahuan (kuis)**
- 15 soal pilihan ganda, diambil acak dari bank soal sesuai spesialisasi (motor/mobil/derek). Batas waktu 20 menit.
- **Lulus jika skor >= 70%** (minimal 11 dari 15). Ambang ini desain sendiri dan tidak bersumber dari regulasi.
- Maksimal 3 percobaan, dengan jeda 24 jam antar percobaan.
- Jenis Bengkel cukup diwakili satu mekanik. Jenis Derek memakai bank soal keselamatan penderekan + dasar kendaraan.

**Tahap 4: Review admin**
- Admin mencocokkan wajah selfie dengan KTP, keterbacaan dan masa berlaku SIM, kecocokan nama KTP–SIM–STNK, keaslian foto kerja (kode unik), dan skor kuis.
- Opsional: video call 5–10 menit (WhatsApp/Google Meet, gratis) bila ragu.
- Keputusan: `verified`, `needs_revision` (dengan catatan dokumen yang harus diulang), atau `rejected` (wajib isi alasan). Target SLA 3 hari kerja.

**Tahap 5: Masa percobaan**
- 10 order pertama atau 30 hari, mana yang lebih dulu.
- Selama probation: maksimal 3 order aktif per hari, hanya layanan ringan (montir: servis ringan, ganti oli, ban, aki, busi; bukan overhaul), dan label "Mitra Baru" terlihat pelanggan.
- Lulus probation bila rating rata-rata >= 4,5 dari minimal 5 ulasan dan tidak ada komplain berat. Bila rata-rata < 4,0 atau ada 2 komplain valid, status menjadi `suspended` untuk ditinjau admin. Semua angka adalah desain sendiri.

### 6.3 Contoh soal kuis (dengan kunci jawaban)

Kunci jawaban disusun dari pengetahuan teknis umum perawatan kendaraan dan bersifat konseptual (nilai numerik dihindari kecuali yang baku). Nilai spesifik per model kendaraan harus selalu merujuk buku pedoman pemilik. **Belum diverifikasi butir per butir terhadap modul SKKNI; sebaiknya ditinjau dosen/guru otomotif sebelum dipakai.**

**Motor**

1. Fungsi utama busi pada mesin bensin adalah…
   A. Mengatur campuran udara dan bahan bakar
   B. **Memercikkan bunga api untuk membakar campuran udara–bahan bakar di ruang bakar** ✔
   C. Mengisi ulang aki
   D. Mendinginkan kepala silinder

2. Elektroda busi tampak hitam, basah, dan berkerak karbon. Kemungkinan penyebab paling umum adalah…
   A. Campuran terlalu kurus
   B. **Campuran terlalu kaya atau oli ikut terbakar** ✔
   C. Tegangan aki terlalu tinggi
   D. Tekanan ban kurang

3. Pada motor matic (CVT), komponen yang meneruskan putaran dari pulley primer ke pulley sekunder adalah…
   A. Rantai keteng
   B. **V-belt (sabuk CVT)** ✔
   C. Kabel gas
   D. Kampas rem

4. Motor matic terasa bergetar ("gredek") saat mulai berjalan dari posisi diam. Komponen yang paling dulu diperiksa adalah…
   A. Lampu depan
   B. **Kampas kopling sentrifugal dan rumah kopling (mangkok)** ✔
   C. Filter bensin
   D. Spion

5. Komponen yang menaikkan tegangan rendah menjadi tegangan tinggi untuk busi adalah…
   A. Regulator/rectifier
   B. Starter
   C. **Koil pengapian (ignition coil)** ✔
   D. Sekring

6. Rantai roda motor disetel terlalu kencang. Akibatnya…
   A. Konsumsi bensin turun
   B. **Gir dan rantai lebih cepat aus serta bantalan (bearing) terbebani** ✔
   C. Rem lebih pakem
   D. Lampu lebih terang

**Mobil / umum**

7. Tegangan nominal aki pada mobil penumpang dan kebanyakan sepeda motor adalah…
   A. 6 volt
   B. **12 volt** ✔
   C. 24 volt
   D. 220 volt

8. Pada oli berkode SAE 10W-40, angka dan huruf "10W" menunjukkan…
   A. Kandungan aditif 10%
   B. **Tingkat kekentalan oli pada suhu dingin (W = winter)** ✔
   C. Interval ganti oli 10.000 km
   D. Kekentalan pada suhu kerja tinggi

9. Lampu indikator tekanan oli menyala ketika mesin hidup. Tindakan yang benar adalah…
   A. Lanjutkan perjalanan sampai bengkel terdekat
   B. **Matikan mesin secepatnya, lalu periksa level dan kebocoran oli** ✔
   C. Tambah putaran mesin agar tekanan naik
   D. Abaikan bila mesin masih terdengar normal

10. Pedal rem terasa empuk ("ngempos") dan harus diinjak dalam. Penyebab umum dan tindakannya adalah…
    A. Ban kempis, jadi dipompa
    B. **Ada udara di saluran hidrolik, jadi dilakukan bleeding (buang angin) rem** ✔
    C. Aki lemah, jadi aki dicas
    D. Oli mesin kurang, jadi oli ditambah

11. Minyak rem DOT 3/DOT 4 perlu diganti berkala terutama karena…
    A. Warnanya berubah
    B. **Bersifat higroskopis (menyerap air) sehingga titik didihnya turun** ✔
    C. Mudah menguap habis
    D. Merusak cat bodi bila tidak diganti

12. Tekanan angin ban yang direkomendasikan untuk mobil penumpang sebaiknya dilihat pada…
    A. Angka maksimum di dinding ban
    B. **Stiker/plakat dari pabrikan (biasanya di pilar pintu pengemudi) atau buku pedoman pemilik** ✔
    C. Perkiraan montir
    D. Ukuran pelek

13. Mengapa tutup radiator tidak boleh dibuka saat mesin masih panas?
    A. Air radiator akan membeku
    B. **Cairan pendingin bertekanan dan panas bisa menyembur dan melukai** ✔
    C. Kipas radiator akan mati
    D. Termostat akan hilang

14. Mobil injeksi brebet dan lampu "Check Engine" menyala. Langkah diagnosis awal yang paling tepat adalah…
    A. Langsung mengganti semua busi
    B. **Membaca kode kerusakan (DTC) dengan scanner OBD** ✔
    C. Menguras tangki bensin
    D. Mengganti aki

**Derek (keselamatan)**

15. Mobil penggerak empat roda (AWD/4WD) yang mogok sebaiknya diangkut dengan…
    A. Diderek dengan roda depan diangkat dan roda belakang menyentuh jalan
    B. **Derek flatbed (car carrier) sehingga semua roda tidak berputar di jalan** ✔
    C. Ditarik dengan tali oleh mobil biasa
    D. Didorong manual

Saran: buat bank soal minimal 40 butir per spesialisasi agar pengacakan efektif. Simpan kunci jawaban **hanya di server** (tabel tanpa akses SELECT untuk mitra), lalu nilai lewat fungsi Postgres (`security definer`) agar kunci tidak bocor ke aplikasi.

### 6.4 Kebutuhan teknis (Supabase free tier)

Batas free tier: database 500 MB, file storage 1 GB, upload maksimal 50 MB per file, egress 5 GB, 50.000 MAU, dan proyek dijeda setelah 1 minggu tanpa aktivitas ([Supabase Pricing, Primer](https://supabase.com/pricing)). Karena itu **kompres foto di sisi Flutter** (mis. `image_picker` dengan `maxWidth: 1280, imageQuality: 70`, kira-kira 150–300 KB per foto), dan hapus dokumen yang sudah tidak diperlukan.

**Skema tabel (ringkas)**

```sql
-- Peran pengguna
create type user_role as enum ('customer','partner','admin');
alter table profiles add column role user_role not null default 'customer';

create type partner_type as enum ('montir_keliling','bengkel_umkm','jasa_derek');
create type verification_status as enum
  ('draft','pending_verification','needs_revision','verified','rejected','suspended');

create table partner_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  partner_type partner_type not null,
  full_name text not null,
  nik_last4 char(4),                 -- NIK utuh TIDAK disimpan
  specialization text[],             -- {'motor','mobil'}
  experience_years int check (experience_years between 0 and 60),
  service_area text,
  business_name text, business_address text, lat double precision, lng double precision, -- bengkel
  tow_type text, tow_capacity_kg int,                                                     -- derek
  nib_number text,                   -- opsional
  status verification_status not null default 'draft',
  is_probation boolean not null default true,
  probation_jobs_done int not null default 0,
  quiz_passed boolean not null default false,
  consent_version text, consent_at timestamptz,
  reviewer_id uuid references auth.users(id),
  review_note text, reviewed_at timestamptz,
  submitted_at timestamptz, created_at timestamptz default now(),
  unique (user_id)
);

create table partner_documents (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references partner_applications(id) on delete cascade,
  doc_type text not null check (doc_type in
    ('ktp','selfie_ktp','sim','stnk','kir','nib','skck','certificate','work_photo','toolkit','workshop_photo','tow_truck_photo')),
  storage_path text not null,        -- '{user_id}/{application_id}/{doc_type}-{uuid}.jpg'
  is_verified boolean,
  expires_on date,                   -- masa berlaku SIM/STNK/KIR
  created_at timestamptz default now()
);

create table quiz_questions (       -- tidak bisa di-SELECT langsung oleh mitra
  id serial primary key, category text not null, question text not null,
  options jsonb not null, correct_index int not null, active boolean default true
);

create table quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  question_ids int[] not null, answers int[], score int, total int,
  passed boolean, started_at timestamptz default now(), finished_at timestamptz
);
```

**Aturan penegakan "belum verified tidak bisa online / terima order"**

```sql
-- di tabel partner/status online yang sudah ada (mis. partners.is_online)
create or replace function enforce_verified_online() returns trigger as $$
begin
  if new.is_online and not exists (
     select 1 from partner_applications
     where user_id = new.user_id and status = 'verified') then
    raise exception 'Mitra belum terverifikasi tidak dapat online';
  end if;
  return new;
end $$ language plpgsql security definer;

create trigger trg_verified_online before insert or update of is_online on partners
for each row execute function enforce_verified_online();
```

Tambahkan juga kondisi `status = 'verified'` pada RLS/policy tabel `orders`, sehingga mitra hanya bisa menerima (update `partner_id`) jika terverifikasi. Batas order probation (maks 3 per hari) bisa dicek di fungsi `accept_order()`.

**RLS inti**
- `partner_applications`: mitra boleh `select`/`update` baris miliknya **hanya saat** `status in ('draft','needs_revision')`, dan tidak boleh mengubah kolom `status`, `reviewer_id`, dan sejenisnya. Gunakan fungsi `submit_application()` untuk mengubah status `draft` menjadi `pending_verification`, serta cek kelengkapan dokumen dan `quiz_passed`. Admin boleh semua.
- Pengecekan admin: `exists (select 1 from profiles where id = auth.uid() and role = 'admin')`, dibungkus fungsi `is_admin()` (`security definer`).
- `quiz_attempts`: dibuat dan dinilai lewat fungsi RPC `start_quiz()` / `submit_quiz(answers)` agar skor tidak bisa dipalsukan dari klien.

**Storage**
- Buat bucket **privat** `partner-docs` (bukan public). Pada bucket publik, siapa pun yang tahu path bisa mengunduh tanpa memandang policy ([Supabase Storage Access Control, Primer](https://supabase.com/docs/guides/storage/security/access-control)).
- Storage menolak semua operasi sampai ada policy di `storage.objects` yang mengizinkan ([Supabase, Primer](https://supabase.com/docs/guides/storage/security/access-control)). Contoh policy:

```sql
-- Mitra hanya boleh upload ke folder miliknya
create policy "partner upload own docs" on storage.objects for insert to authenticated
with check (bucket_id = 'partner-docs' and (storage.foldername(name))[1] = auth.uid()::text);

-- Mitra hanya boleh membaca file miliknya
create policy "partner read own docs" on storage.objects for select to authenticated
using (bucket_id = 'partner-docs' and (storage.foldername(name))[1] = auth.uid()::text);

-- Admin boleh membaca & menghapus semua dokumen
create policy "admin read docs" on storage.objects for select to authenticated
using (bucket_id = 'partner-docs' and is_admin());
create policy "admin delete docs" on storage.objects for delete to authenticated
using (bucket_id = 'partner-docs' and is_admin());
```

- Admin melihat dokumen lewat `createSignedUrl(path, 60)` (berlaku 60 detik). Policy dicek saat signed URL dibuat, lalu URL berlaku sampai kedaluwarsa tanpa pengecekan ulang ([Supabase, Primer](https://supabase.com/docs/guides/storage/security/access-control)), jadi buat masa berlakunya pendek.
- **Jangan** taruh service/secret key di aplikasi Flutter karena secret key melewati semua policy ([Supabase, Primer](https://supabase.com/docs/guides/storage/security/access-control)).
- Hindari policy upload "bersama" yang digabung dengan policy baca per-user, karena kombinasi itu memungkinkan pengguna menulis ke folder orang lain ([Supabase, Primer](https://supabase.com/docs/guides/storage/security/access-control)).

**Layar yang dibutuhkan**
- Mitra: Wizard pendaftaran (4 langkah, ada progress bar), Kuis, Status Verifikasi (pending/revisi/ditolak + alasan), dan toggle "Online" yang nonaktif (abu-abu + penjelasan) bila belum verified.
- Admin (bisa di aplikasi yang sama dengan menu tersembunyi untuk `role = admin`): Daftar pengajuan (filter status/tipe), Detail pengajuan (galeri dokumen via signed URL, skor kuis, checklist verifikasi), dan tombol Setujui / Minta Revisi / Tolak (wajib alasan).

### 6.5 Penanganan privasi

1. **Minimalkan data.** Tidak menyimpan NIK utuh (hanya 4 digit terakhir), tidak menyimpan isi SKCK, dan tidak melakukan pengenalan wajah otomatis.
2. **Bucket privat + RLS + signed URL 60 detik**, dan semua akses admin tercatat (tabel `document_access_log` sederhana: admin_id, document_id, waktu).
3. **Retensi dan penghapusan** (UU PDP Pasal 43–44):
   - Saat `rejected`: hapus semua file di `partner-docs/{user_id}/` lewat Storage API (`remove([...])`) segera setelah keputusan, simpan hanya alasan penolakan.
   - Saat `verified`: hapus foto **KTP dan selfie-KTP** dalam 30 hari dan simpan hanya `nik_last4`, `ktp_verified_at`, dan `reviewer_id`. Simpan SIM/STNK/KIR selama masih dipakai untuk pengecekan masa berlaku.
   - Tombol "Hapus akun & data saya" di pengaturan.
4. **Tampilan tersamar.** NIK ditampilkan `**** **** **** 1234`, dan nomor SIM/STNK ditampilkan sebagian.
5. **Insiden.** Dokumentasikan prosedur pemberitahuan dalam 3 x 24 jam (Pasal 46), walau hanya untuk proyek.
6. **Data dummy saat demo.** Gunakan KTP/SIM contoh buatan sendiri (bertanda "CONTOH"), jangan pakai dokumen asli orang lain.

### 6.6 Contoh teks checkbox persetujuan

> ☐ Saya menyetujui MontirGo memproses data pribadi saya, yaitu nama, nomor HP, foto KTP, foto selfie dengan KTP, SIM, STNK/KIR (bila ada), foto hasil kerja, dan dokumen pendukung lain yang saya unggah, **hanya untuk tujuan verifikasi identitas dan keahlian sebagai mitra** serta keamanan layanan. Dokumen disimpan terenkripsi di penyimpanan privat dan hanya dapat dilihat oleh admin verifikasi. Foto KTP akan dihapus paling lambat 30 hari setelah verifikasi selesai, dan seluruh dokumen akan dihapus jika pendaftaran ditolak atau saya menghapus akun. Saya dapat menarik persetujuan dan meminta penghapusan data kapan saja melalui menu Pengaturan > Privasi. (Versi persetujuan: v1.0)

Checkbox tidak boleh tercentang otomatis. Simpan `consent_version` dan `consent_at` (UU PDP Pasal 20 dan 22).

Catatan jujur untuk laporan: Supabase mengenkripsi data at-rest di infrastrukturnya. Klaim "terenkripsi" di teks persetujuan sebaiknya diverifikasi dari dokumentasi keamanan Supabase sebelum dipakai (**belum terverifikasi** dalam riset ini). Alternatifnya, hapus kata "terenkripsi".

---

## Keterbatasan riset

- Halaman syarat mitra resmi Otoklix, AHASS (rekrutmen), aplikasi montir panggilan, dan penyedia derek online tidak ditemukan, sehingga bagian 1.1 sebagian besar bersumber sekunder.
- Situs YourMechanic menolak akses otomatis (403), dan isi PDF Permenperin 34/2020 serta publikasi BPS tidak terbaca otomatis.
- Status hukum terbaru PP perizinan berbasis risiko (PP 5/2021 vs PP 28/2025) dan tingkat risiko KBLI bengkel belum dicek langsung di OSS.
- Ini bukan nasihat hukum. Untuk penerapan komersial nyata, konsultasikan dengan ahli hukum.

---

## Sumber

**Primer: regulasi dan pemerintah**
- JDIH Kemnaker, Kepmenaker 97/2018: https://jdih.kemnaker.go.id/peraturan/detail/1748/keputusan-menteri-ketenagakerjaan-nomor-97-tahun-2018
- JDIH Kemnaker, Kepmenaker 147/2019: https://jdih.kemnaker.go.id/peraturan/detail/2845/keputusan-menaker-nomor-147-tahun-2019
- JDIH Kemnaker, Kepmenaker 116/2004: https://jdih.kemnaker.go.id/peraturan/detail/641/keputusan-menteri-ketenagakerjaan-nomor-116-tahun-2004
- JDIH Kemnaker, Kepmenakertrans 95/2005: https://jdih.kemnaker.go.id/peraturan/detail/652/keputusan-menakertrans-nomor-95-tahun-2005
- UU 22/2009 LLAJ (JDIH Kemenkeu): https://jdih.kemenkeu.go.id/fulltext/2009/22TAHUN2009UU.htm
- UU 27/2022 PDP (JDIH Kemenkeu PDF): https://jdih.kemenkeu.go.id/download/46c17b53-4a45-411c-9b76-c6799e5769fc/UU_Nomor_27_Tahun_2022%20Perlindungan%20Data%20Pribadi.pdf
- UU 27/2022 PDP (JDIH Komdigi): https://jdih.komdigi.go.id/produk_hukum/view/id/832/t/undangundang%25
- Anotasi MK UU PDP: https://s.mkri.id/public/content/infoumum/undang/pdf/Anotasi_151_UU%20No.%2027%20thn%202022%20PDP%20-hype.pdf
- OSS KBLI 45201: https://oss.go.id/en/kbli/detail/afd2bbcb-f44f-4759-b5b3-3d43dfbff8b1
- OSS KBLI 95311: https://oss.go.id/en/kbli/detail/0297c43a-e963-5bd8-8758-65e72c94c931
- OSS KBLI 45407: https://oss.go.id/en/kbli/detail/6cb707c4-466d-41dc-bf83-a357acab5f83
- OSS KBLI 95320: https://oss.go.id/en/kbli/detail/53113909-a72a-5f92-a6af-79ff30d9ba61
- OSS KBLI (entri 45405, dari ringkasan pencarian): https://oss.go.id/en/kbli/detail/8b81d5e8-d742-4990-a970-395e4cc324a7
- DJP FAQ NIK sebagai NPWP: https://www.pajak.go.id/system/files/2023-12/FAQ%20Terkait%20NIK-NPWP_0.pdf
- DJP Siaran Pers PMK 112/2022: https://www.pajak.go.id/sites/default/files/2022-07/SP-43%202022%20NPWP%20Format%20Baru%20PMK%20112%202022.pdf
- Permenaker 11/2013 (PBK): https://peraturan.bpk.go.id/Download/138280/Kemnaker%20No.%2011%20Tahun%202013.pdf
- Permenperin 34/2020: https://peraturan.bpk.go.id/Download/160030/Permenperin_No._34_Tahun_2020_1.pdf
- Kepmendikbudristek 244/M/2024 (Spektrum Keahlian SMK): https://kurikulum.kemdikbud.go.id/file/1718354948_manage_file.pdf
- BPS, Keadaan Pekerja di Indonesia Agustus 2025: https://www.bps.go.id/assets/publication/2025/12/23/5fe58c9723acafc73fb95bff/keadaan-pekerja-di-indonesia-agustus-2025.html
- DPR Info Singkat Nov 2025 (pekerja informal): https://berkas.dpr.go.id/pusaka/files/info_singkat/Info%20Singkat-XVII-22-II-P3DI-November-2025-209.pdf

**Primer: perusahaan dan dokumentasi**
- Grab, Mitra Pengemudi: https://www.grab.com/id/driver/transport/
- Gojek Help, Bergabung menjadi mitra GoCar: https://www.gojek.com/help/mitra/bergabung-menjadi-mitra-go-car
- Wrench, Why do we require an ASE certification: https://wrench.com/blog/why-do-we-require-an-ase-certification/
- Lowongan Wrench (Paylocity): https://recruiting.paylocity.com/recruiting/jobs/details/4357470
- Uber, Driver screening: https://www.uber.com/us/en/ride/safety/driver-screening/
- YourMechanic blog (403, belum terverifikasi): https://www.yourmechanic.com/blog/the-mechanic-hiring-process-by-dora-gyulai
- Lowongan YourMechanic: https://yourmechanic.theresumator.com/apply/h77OXI/EARN-UP-TO-1500WEEK-FIX-CARS-AS-A-MOBILE-MECHANIC
- Otoklix daftar bengkel: https://otoklix.com/bengkel
- Auto2000, montir terdekat: https://auto2000.co.id/berita-dan-tips/montir-terdekat
- Supabase Pricing: https://supabase.com/pricing
- Supabase Storage Access Control: https://supabase.com/docs/guides/storage/security/access-control

**Sekunder**
- SWA, Otoklix: https://swa.co.id/read/330045/martin-reyhan-dkk-lewat-otoklix-hubungkan-bengkel-dengan-pelanggan
- Otomotifnet/Gridoto, Wahana Mobile Service: https://otomotifnet.gridoto.com/read/231118728/wahana-mobile-service-servis-motor-bisa-dilakukan-di-rumah
- Gridoto, booking home service Honda: https://www.gridoto.com/read/223939383/bisa-sambil-ngopi-di-rumah-ini-cara-booking-layanan-home-service-motor-honda
- Oto.com, Federal Oil sertifikasi BNSP mekanik: https://www.oto.com/berita-motor/federal-oil-gelar-kontes-dan-serahkan-sertifikasi-bnsp-ke-ratusan-mekanik
- Detik, banyak orang RI belum punya sertifikasi kerja: https://finance.detik.com/berita-ekonomi-bisnis/d-7992490/banyak-orang-ri-yang-belum-punya-sertifikasi-kerja
- Detik, syarat daftar Gojek motor: https://finance.detik.com/berita-ekonomi-bisnis/d-6166618/syarat-dan-cara-daftar-driver-gojek-2022-untuk-mitra-pengemudi-motor
- Kontan, pekerja informal: https://nasional.kontan.co.id/news/pekerja-informal-masih-mendominasi-pasar-kerja-ri-capai-5793
- Jurnal UNY, uji kompetensi LSP otomotif: https://journal.uny.ac.id/index.php/jpvo/article/download/24167/12333
- SK Lisensi LSP SMKN 1 Tengaran: https://lsp.smkn1tengaran.sch.id/web/assets/docs/SK%20Lisensi%202021_watermark.pdf
- NU Online, BBPLK Bandung: https://nu.or.id/nasional/tingkatkan-kemampuan-sdm-bidang-otomotif-pelatihan-bbplk-bandung-gandeng-mitsubishi-B6M5E
- Bisnis, BLK gandeng Mitsubishi: https://kabar24.bisnis.com/read/20190616/15/934180/balai-latihan-kerja-gandeng-mitsubishi
- Kompas TV, SKCK online: https://www.kompas.tv/nasional/426558/cara-pembuatan-skck-terbaru-secara-online-dan-offline-cek-syaratnya
- Hukumonline, sanksi tidak punya NIB: https://www.hukumonline.com/klinik/a/adakah-sanksi-tidak-punya-nib-lt650be1432ba5c
- kbli.co.id 45201: https://kbli.co.id/45201
- Direktori KBLI Unpad 52219: https://dpb.unpad.ac.id/kbli2025/52219/
- pasal.id, UU 22/2009 Pasal 80: https://pasal.id/peraturan/uu/uu-no-22-tahun-2009/pasal-80
- Wikisource, teks UU 27/2022: https://id.wikisource.org/wiki/Undang-Undang_Republik_Indonesia_Nomor_27_Tahun_2022
