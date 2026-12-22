import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../core/app_icons.dart';
import 'profile.dart';
import 'vehicle.dart';

/// Versi teks persetujuan data pribadi (UU PDP) yang disetujui mitra.
const String kVersiPersetujuan = 'v1.0';

const int kKuisJumlahSoal = 15;
const int kKuisMinBenar = 11;
const int kKuisMaksPercobaan = 3;
const Duration kKuisBatasWaktu = Duration(minutes: 20);
const Duration kKuisJeda = Duration(hours: 24);
const Duration kJedaDaftarUlang = Duration(days: 7);

/// Jenis foto pada pendaftaran. [db] = nilai `doc_type` di database.
enum JenisDokumen {
  ktp('ktp', 'Foto KTP', 'Seluruh kartu terlihat jelas'),
  selfieKtp(
    'selfie_ktp',
    'Selfie memegang KTP',
    'Wajah dan KTP terlihat jelas',
  ),
  sim('sim', 'SIM', 'Masih berlaku dan tidak buram'),
  stnk('stnk', 'STNK kendaraan kerja', 'Kendaraan yang kamu pakai bekerja'),
  kir('kir', 'Bukti KIR truk derek', 'Bukti uji berkala yang masih berlaku'),
  nib('nib', 'NIB usaha', 'Nomor Induk Berusaha dari OSS'),
  sertifikat('certificate', 'Sertifikat keahlian', 'BNSP, BLK, pabrikan, SMK'),
  hasilKerja('work_photo', 'Foto hasil kerja', 'Pekerjaan yang kamu kerjakan'),
  peralatan('toolkit', 'Foto peralatan kerja', 'Alat yang kamu bawa'),
  bengkel('workshop_photo', 'Foto bengkel', 'Tampak depan dan area kerja'),
  trukDerek(
    'tow_truck_photo',
    'Foto truk derek',
    'Tampak samping, pelat nomor terlihat',
  );

  const JenisDokumen(this.db, this.label, this.keterangan);

  final String db;
  final String label;
  final String keterangan;

  static JenisDokumen dari(String db) => values.firstWhere((j) => j.db == db);

  IconData get ikon => switch (this) {
    ktp => AppIcons.identificationCard,
    selfieKtp => AppIcons.userFocus,
    sim => AppIcons.steeringWheel,
    stnk => AppIcons.motorcycle,
    kir => AppIcons.clipboardText,
    nib => AppIcons.storefront,
    sertifikat => AppIcons.certificate,
    hasilKerja => AppIcons.wrench,
    peralatan => AppIcons.toolbox,
    bengkel => AppIcons.storefront,
    trukDerek => AppIcons.truck,
  };
}

/// Satu foto yang diminta: jenis dan urutannya (foto hasil kerja 1–3).
typedef SlotFoto = (JenisDokumen jenis, int slot);

/// Nama foto untuk satu slot, mis. "Foto hasil kerja 2".
String labelSlot(SlotFoto s) => switch (s) {
  (JenisDokumen.bengkel, 1) => 'Tampak depan & papan nama',
  (JenisDokumen.bengkel, _) => 'Area kerja bengkel',
  (JenisDokumen.hasilKerja, final n) => 'Foto hasil kerja $n',
  (final jenis, _) => jenis.label,
};

/// Foto langkah 2 (dokumen). Sama dengan `required_documents` di database.
List<SlotFoto> dokumenWajib(PartnerType tipe) => [
  (JenisDokumen.ktp, 1),
  (JenisDokumen.selfieKtp, 1),
  if (tipe != PartnerType.bengkel) ...[
    (JenisDokumen.sim, 1),
    (JenisDokumen.stnk, 1),
  ],
  if (tipe == PartnerType.towing) (JenisDokumen.kir, 1),
];

/// Foto langkah 3 (bukti keahlian).
List<SlotFoto> buktiWajib(PartnerType tipe) => switch (tipe) {
  PartnerType.montir => const [
    (JenisDokumen.hasilKerja, 1),
    (JenisDokumen.hasilKerja, 2),
    (JenisDokumen.hasilKerja, 3),
    (JenisDokumen.peralatan, 1),
  ],
  PartnerType.bengkel => const [
    (JenisDokumen.bengkel, 1),
    (JenisDokumen.bengkel, 2),
  ],
  PartnerType.towing => const [
    (JenisDokumen.trukDerek, 1),
    (JenisDokumen.peralatan, 1),
  ],
};

const List<SlotFoto> dokumenOpsional = [
  (JenisDokumen.sertifikat, 1),
  (JenisDokumen.nib, 1),
];

/// Alat dasar montir (centang di layar 30): nilai database → teks.
const Map<String, String> kAlatMontir = {
  'kunci_ring_pas': 'Kunci ring/pas',
  'obeng': 'Obeng',
  'kunci_busi': 'Kunci busi',
  'tang': 'Tang',
  'tespen': 'Tespen/multimeter',
  'pompa': 'Pompa portabel',
};

const Map<String, String> kJenisDerek = {
  'flatbed': 'Gendong (flatbed)',
  'wheel_lift': 'Angkat roda',
};

/// Pilihan lama pengalaman: tahun minimal → teks.
const Map<int, String> kPengalaman = {
  0: 'Kurang dari 1 tahun',
  1: '1–2 tahun',
  3: '3–5 tahun',
  6: '6–10 tahun',
  11: 'Lebih dari 10 tahun',
};

/// Teks untuk jumlah tahun apa pun: kelompok dengan batas bawah terdekat.
String labelPengalaman(int tahun) =>
    kPengalaman[kPengalaman.keys.lastWhere((t) => t <= tahun)]!;

/// Kategori soal di database → teks di layar admin.
const Map<String, String> kKategoriKuis = {
  'mesin': 'Mesin & komponen',
  'kelistrikan': 'Kelistrikan & aki',
  'keselamatan': 'Keselamatan & SOP',
};

/// Satu baris `partner_documents`.
class DokumenMitra {
  const DokumenMitra({
    required this.id,
    required this.jenis,
    required this.slot,
    required this.path,
    this.diterima,
  });

  final String id;
  final JenisDokumen jenis;
  final int slot;
  final String path;

  /// Null = belum diperiksa, false = admin meminta foto diunggah ulang.
  final bool? diterima;

  SlotFoto get slotFoto => (jenis, slot);
  bool get perluUlang => diterima == false;

  /// Data contoh dari seed.sql: tidak ada filenya di penyimpanan.
  bool get contoh => path.startsWith('contoh/');

  factory DokumenMitra.fromMap(Map<String, dynamic> m) => DokumenMitra(
    id: m['id'] as String,
    jenis: JenisDokumen.dari(m['doc_type'] as String),
    slot: m['slot'] as int,
    path: m['storage_path'] as String,
    diterima: m['is_verified'] as bool?,
  );
}

/// Satu percobaan kuis (`quiz_attempts`).
class HasilKuis {
  const HasilKuis({
    required this.id,
    required this.mulai,
    this.selesai,
    this.skor,
    this.total = kKuisJumlahSoal,
    this.lulus = false,
    this.perKategori = const {},
  });

  final String id;
  final DateTime mulai;
  final DateTime? selesai;
  final int? skor;
  final int total;
  final bool lulus;
  final Map<String, int> perKategori;

  bool get masihBerjalan =>
      selesai == null && clock.now().difference(mulai) < kKuisBatasWaktu;

  int get persen => total == 0 ? 0 : ((skor ?? 0) * 100 / total).round();

  factory HasilKuis.fromMap(Map<String, dynamic> m) => HasilKuis(
    id: m['id'] as String,
    mulai: DateTime.parse(m['started_at'] as String),
    selesai: m['finished_at'] == null
        ? null
        : DateTime.parse(m['finished_at'] as String),
    skor: m['score'] as int?,
    total: m['total'] as int,
    lulus: (m['passed'] as bool?) ?? false,
    perKategori: {
      for (final e in ((m['category_scores'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    },
  );
}

class SoalKuis {
  const SoalKuis(this.pertanyaan, this.pilihan);

  final String pertanyaan;
  final List<String> pilihan;
}

/// Kuis yang sedang dikerjakan. Kunci jawaban tidak pernah sampai ke sini;
/// penilaian dilakukan di database.
class SesiKuis {
  const SesiKuis({required this.id, required this.batas, required this.soal});

  final String id;
  final DateTime batas;
  final List<SoalKuis> soal;

  /// Memakai sisa detik dari server, jadi jam HP yang salah tidak berpengaruh.
  factory SesiKuis.fromMap(Map<String, dynamic> m) => SesiKuis(
    id: m['attempt_id'] as String,
    batas: clock.now().add(Duration(seconds: m['seconds_left'] as int)),
    soal: [
      for (final s in m['questions'] as List)
        SoalKuis(s['question'] as String, List<String>.from(s['options'])),
    ],
  );
}

/// Pengajuan seorang mitra (`partner_applications`) beserta foto dan kuisnya.
class PengajuanMitra {
  const PengajuanMitra({
    required this.id,
    required this.userId,
    required this.kodeFoto,
    this.nikAkhir,
    this.setuju = false,
    this.spesialisasi = const {},
    this.pengalaman,
    this.alat = const {},
    this.namaReferensi,
    this.hpReferensi,
    this.namaBengkel,
    this.alamatBengkel,
    this.latBengkel,
    this.lngBengkel,
    this.namaMekanik,
    this.jenisDerek,
    this.kapasitasDerek,
    this.kuisLulus = false,
    this.dikirim,
    this.catatanAdmin,
    this.ditinjau,
    this.dokumen = const [],
    this.kuis = const [],
    this.profil,
  });

  final String id;
  final String userId;

  /// Ditulis di kertas pada foto hasil kerja, supaya foto comotan ketahuan.
  final String kodeFoto;
  final String? nikAkhir;
  final bool setuju;
  final Set<VehicleType> spesialisasi;
  final int? pengalaman;
  final Set<String> alat;
  final String? namaReferensi;
  final String? hpReferensi;
  final String? namaBengkel;
  final String? alamatBengkel;
  final double? latBengkel;
  final double? lngBengkel;
  final String? namaMekanik;
  final String? jenisDerek;
  final int? kapasitasDerek;
  final bool kuisLulus;
  final DateTime? dikirim;
  final String? catatanAdmin;
  final DateTime? ditinjau;
  final List<DokumenMitra> dokumen;

  /// Percobaan kuis, terbaru dulu.
  final List<HasilKuis> kuis;

  /// Diisi untuk layar admin.
  final Profile? profil;

  DokumenMitra? foto(SlotFoto s) =>
      dokumen.where((d) => d.slotFoto == s).firstOrNull;

  bool _fotoLengkap(List<SlotFoto> wajib) => wajib.every((s) {
    final d = foto(s);
    return d != null && !d.perluUlang;
  });

  bool dokumenLengkap(PartnerType tipe) =>
      nikAkhir != null && setuju && _fotoLengkap(dokumenWajib(tipe));

  bool dataKeahlianLengkap(PartnerType tipe) =>
      pengalaman != null &&
      switch (tipe) {
        PartnerType.montir => spesialisasi.isNotEmpty,
        PartnerType.bengkel =>
          spesialisasi.isNotEmpty &&
              namaBengkel != null &&
              alamatBengkel != null &&
              latBengkel != null &&
              namaMekanik != null,
        PartnerType.towing => jenisDerek != null && kapasitasDerek != null,
      };

  bool keahlianLengkap(PartnerType tipe) =>
      dataKeahlianLengkap(tipe) && _fotoLengkap(buktiWajib(tipe));

  /// Hasil yang ditampilkan ke admin: percobaan yang lulus, atau yang terakhir.
  HasilKuis? get kuisTerbaik =>
      kuis.where((k) => k.lulus).firstOrNull ?? kuis.firstOrNull;

  int get sisaPercobaan {
    final terpakai = kuis.where((k) => !k.masihBerjalan).length;
    return terpakai >= kKuisMaksPercobaan ? 0 : kKuisMaksPercobaan - terpakai;
  }

  /// Kapan kuis boleh diulang. Null = sekarang boleh (atau dilanjutkan).
  DateTime? get kuisBolehLagi {
    final terakhir = kuis.firstOrNull;
    if (terakhir == null || terakhir.masihBerjalan) return null;
    final boleh = (terakhir.selesai ?? terakhir.mulai).add(kKuisJeda);
    return boleh.isAfter(clock.now()) ? boleh : null;
  }

  /// Kapan pengajuan yang ditolak boleh diulang. Null = sekarang boleh.
  DateTime? get daftarUlangMulai {
    final boleh = ditinjau?.add(kJedaDaftarUlang);
    return boleh != null && boleh.isAfter(clock.now()) ? boleh : null;
  }

  factory PengajuanMitra.fromMap(
    Map<String, dynamic> m, {
    List<HasilKuis> kuis = const [],
    Profile? profil,
  }) {
    DateTime? waktu(String kolom) =>
        m[kolom] == null ? null : DateTime.parse(m[kolom] as String);
    return PengajuanMitra(
      id: m['id'] as String,
      userId: m['user_id'] as String,
      kodeFoto: m['photo_code'] as String,
      nikAkhir: m['nik_last4'] as String?,
      setuju: m['consent_at'] != null,
      spesialisasi: {
        for (final v in (m['specialization'] as List?) ?? const [])
          VehicleType.dari(v as String),
      },
      pengalaman: m['experience_years'] as int?,
      alat: {...List<String>.from((m['tools'] as List?) ?? const [])},
      namaReferensi: m['reference_name'] as String?,
      hpReferensi: m['reference_phone'] as String?,
      namaBengkel: m['business_name'] as String?,
      alamatBengkel: m['business_address'] as String?,
      latBengkel: (m['business_lat'] as num?)?.toDouble(),
      lngBengkel: (m['business_lng'] as num?)?.toDouble(),
      namaMekanik: m['mechanic_name'] as String?,
      jenisDerek: m['tow_type'] as String?,
      kapasitasDerek: m['tow_capacity_kg'] as int?,
      kuisLulus: (m['quiz_passed'] as bool?) ?? false,
      dikirim: waktu('submitted_at'),
      catatanAdmin: m['review_note'] as String?,
      ditinjau: waktu('reviewed_at'),
      dokumen: [
        for (final d in (m['partner_documents'] as List?) ?? const [])
          DokumenMitra.fromMap(Map<String, dynamic>.from(d as Map)),
      ],
      kuis: kuis,
      profil: profil,
    );
  }
}

/// Isian yang disimpan. Null = tidak diubah, teks kosong = dikosongkan.
class IsianPengajuan {
  const IsianPengajuan({
    this.nikAkhir,
    this.setuju = false,
    this.spesialisasi,
    this.pengalaman,
    this.alat,
    this.namaReferensi,
    this.hpReferensi,
    this.namaBengkel,
    this.alamatBengkel,
    this.latBengkel,
    this.lngBengkel,
    this.namaMekanik,
    this.jenisDerek,
    this.kapasitasDerek,
  });

  final String? nikAkhir;
  final bool setuju;
  final Set<VehicleType>? spesialisasi;
  final int? pengalaman;
  final Set<String>? alat;
  final String? namaReferensi;
  final String? hpReferensi;
  final String? namaBengkel;
  final String? alamatBengkel;
  final double? latBengkel;
  final double? lngBengkel;
  final String? namaMekanik;
  final String? jenisDerek;
  final int? kapasitasDerek;

  Map<String, dynamic> keParams() => {
    'p_nik_last4': ?nikAkhir,
    if (setuju) 'p_consent_version': kVersiPersetujuan,
    if (spesialisasi != null)
      'p_specialization': [for (final v in spesialisasi!) v.name],
    'p_experience_years': ?pengalaman,
    if (alat != null) 'p_tools': [...alat!],
    'p_reference_name': ?namaReferensi,
    'p_reference_phone': ?hpReferensi,
    'p_business_name': ?namaBengkel,
    'p_business_address': ?alamatBengkel,
    'p_business_lat': ?latBengkel,
    'p_business_lng': ?lngBengkel,
    'p_mechanic_name': ?namaMekanik,
    'p_tow_type': ?jenisDerek,
    'p_tow_capacity_kg': ?kapasitasDerek,
  };
}
