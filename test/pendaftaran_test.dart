import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/pengajuan_mitra.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/ambil_foto.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _montir = Profile(
  id: 'u-dedi',
  fullName: 'Dedi Kurniawan',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.draft,
  isDemo: true,
);
const _bengkel = Profile(
  id: 'u-dedi',
  fullName: 'Sari Lestari',
  role: UserRole.partner,
  partnerType: PartnerType.bengkel,
  verificationStatus: VerificationStatus.draft,
);
const _derek = Profile(
  id: 'u-dedi',
  fullName: 'Eko Prasetyo',
  role: UserRole.partner,
  partnerType: PartnerType.towing,
  verificationStatus: VerificationStatus.draft,
);

class _Uji {
  final profil = FakeProfileService();
  late final daftar = FakePendaftaranService(profil);
  final notifikasi = FakeNotificationService();
  final mitra = FakeMitraService();
  final katalog = FakeCatalogService();
}

Future<void> _tunggu(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _ketuk(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _tunggu(tester);
}

/// Menjalankan aplikasi sebagai [profil].
Future<_Uji> _jalankan(
  WidgetTester tester, {
  Profile profil = _montir,
  Size ukuran = const Size(411, 2400),
  double skalaTeks = 1,
  Brightness tema = Brightness.light,
  void Function(_Uji uji)? sebelum,
}) async {
  tester.view.physicalSize = ukuran;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = skalaTeks;
  tester.platformDispatcher.platformBrightnessTestValue = tema;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({'onboarding_sudah_dilihat': true});
  final prefs = await SharedPreferences.getInstance();
  PetaOsm.tileAktif = false;
  sumberFotoUji = () async => FakePendaftaranService.foto;
  addTearDown(() => sumberFotoUji = null);
  final uji = _Uji()..profil.profil[profil.id] = profil;
  sebelum?.call(uji);
  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(FakeAuthService(userIdAwal: profil.id), uji.profil),
      profil: uji.profil,
      layanan: Layanan(
        katalog: uji.katalog,
        kendaraan: FakeVehicleService(),
        pesanan: FakeOrderService(),
        mitra: uji.mitra,
        chat: FakeChatService(),
        pendaftaran: uji.daftar,
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: uji.notifikasi,
      ),
      lokasi: FakeLocationService(IzinLokasi.diizinkan),
    ),
  );
  await _tunggu(tester);
  return uji;
}

/// Draf yang langkah 2 dan 3-nya sudah lengkap.
void _siapKuis(_Uji uji) {
  uji.daftar.tambahContoh(_montir);
  uji.daftar.kuis.clear();
  uji.daftar.baris[_montir.id]!
    ..['quiz_passed'] = false
    ..['submitted_at'] = null;
}

VerificationStatus? _status(_Uji uji) =>
    uji.profil.profil['u-dedi']!.verificationStatus;

bool _aktif(WidgetTester tester, String label) =>
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, label))
        .onPressed !=
    null;

Future<void> _isiKuis(WidgetTester tester) async {
  for (var i = 1; i <= kKuisJumlahSoal; i++) {
    await _ketuk(tester, find.text('B$i'));
    if (i < kKuisJumlahSoal) await _ketuk(tester, find.text('Berikutnya'));
  }
}

HasilKuis _gagal(Duration lalu, {String id = 'q'}) => HasilKuis(
  id: id,
  mulai: clock.now().subtract(lalu),
  selesai: clock.now().subtract(lalu),
  skor: 7,
);

void main() {
  group('Pendaftaran mitra', () {
    testWidgets('montir: dokumen → keahlian → kuis → pengajuan terkirim', (
      tester,
    ) async {
      final uji = await _jalankan(tester);
      expect(find.text('Lengkapi pendaftaranmu'), findsOneWidget);
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));

      // Langkah 2.
      expect(find.text('Langkah 2 dari 4'), findsOneWidget);
      await _ketuk(tester, find.text('Lanjut'));
      expect(find.text('Unggah Foto KTP dulu.'), findsOneWidget);
      for (final foto in [
        'Foto KTP',
        'Selfie memegang KTP',
        'SIM',
        'STNK kendaraan kerja',
      ]) {
        await _ketuk(tester, find.text(foto));
      }
      expect(find.text('Terunggah'), findsNWidgets(4));
      await _ketuk(tester, find.text('Lanjut'));
      expect(find.text('Isi 4 digit terakhir NIK.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1234');
      await _ketuk(tester, find.text('Lanjut'));
      expect(find.textContaining('Centang persetujuan'), findsOneWidget);
      expect(uji.daftar.isian, isEmpty);
      await _ketuk(tester, find.byType(Checkbox));
      await _ketuk(tester, find.text('Lanjut'));

      // Langkah 3.
      expect(find.text('Langkah 3 dari 4'), findsOneWidget);
      expect(find.text('Kode verifikasi kamu: MG-7K42'), findsOneWidget);
      await _ketuk(tester, find.text('Motor'));
      await _ketuk(tester, find.byType(DropdownButtonFormField<int>));
      await tester.tap(find.text('3–5 tahun').last);
      await _tunggu(tester);
      await _ketuk(tester, find.text('Lanjut ke Kuis'));
      expect(find.text('Unggah Foto hasil kerja 1 dulu.'), findsOneWidget);
      for (final foto in ['Foto 1 + kode', 'Foto 2', 'Foto 3']) {
        await _ketuk(tester, find.text(foto));
      }
      await _ketuk(tester, find.text('Foto peralatan kerja'));
      await _ketuk(tester, find.text('Obeng'));
      await _ketuk(tester, find.text('Lanjut ke Kuis'));
      expect(uji.daftar.isian.last['p_specialization'], ['motor']);
      expect(uji.daftar.isian.last['p_experience_years'], 3);
      expect(uji.daftar.isian.last['p_tools'], ['obeng']);

      // Langkah 4.
      expect(find.text('Kuis Kompetensi'), findsOneWidget);
      await _ketuk(tester, find.text('Mulai Kuis'));
      expect(find.text('Soal 1 dari 15'), findsOneWidget);
      await _isiKuis(tester);
      await _ketuk(tester, find.text('Selesai'));
      expect(find.text('Kirim jawaban?'), findsOneWidget);
      await _ketuk(tester, find.text('Kirim'));
      expect(uji.daftar.jawabanTerakhir, List.filled(15, 1));
      expect(find.text('Selamat, kamu lulus!'), findsOneWidget);
      expect(find.text('13/15 (87%)'), findsOneWidget);
      expect(_status(uji), VerificationStatus.pendingVerification);

      await _ketuk(tester, find.text('Lihat Status Pengajuan'));
      expect(find.text('Menunggu Verifikasi'), findsOneWidget);
      expect(find.text('Kuis lulus 13/15'), findsOneWidget);
    });

    testWidgets('foto gagal diunggah: pesan error, status tetap Belum', (
      tester,
    ) async {
      await _jalankan(tester, sebelum: (u) => u.daftar.gagalUnggah = true);
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      await _ketuk(tester, find.text('Foto KTP'));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Terunggah'), findsNothing);
    });

    testWidgets('bengkel: tanpa SIM dan STNK, wajib titik peta', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        profil: _bengkel,
        sebelum: (u) {
          u.daftar.tambahContoh(_bengkel);
          u.daftar.baris['u-dedi']!
            ..['submitted_at'] = null
            ..['business_name'] = 'Sari Motor'
            ..['business_lat'] = null
            ..['business_lng'] = null;
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      expect(find.text('Langkah 3 dari 4'), findsOneWidget);
      expect(find.text('Sari Motor'), findsOneWidget);
      await _ketuk(tester, find.text('Lanjut ke Kuis'));
      expect(find.text('Pilih titik bengkel di peta.'), findsOneWidget);
      expect(uji.daftar.isian, isEmpty);
    });

    testWidgets('derek: minta KIR, jenis derek, dan kapasitas yang wajar', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        profil: _derek,
        sebelum: (u) {
          u.daftar.tambahContoh(_derek);
          u.daftar.baris['u-dedi']!
            ..['submitted_at'] = null
            ..['nik_last4'] = null
            ..['quiz_passed'] = false
            ..['tow_capacity_kg'] = null;
          u.daftar.kuis.clear();
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      expect(find.text('Bukti KIR truk derek'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '9999');
      await _ketuk(tester, find.text('Lanjut'));

      await tester.enterText(find.byType(TextField), '20');
      await _ketuk(tester, find.text('Lanjut ke Kuis'));
      expect(find.textContaining('antara 100 dan 50.000 kg'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2500');
      await _ketuk(tester, find.text('Lanjut ke Kuis'));
      expect(uji.daftar.isian.last['p_tow_capacity_kg'], 2500);
      expect(uji.daftar.isian.last.containsKey('p_specialization'), isFalse);
      expect(find.text('Kuis Kompetensi'), findsOneWidget);
    });
  });

  group('Kuis', () {
    testWidgets('belum lulus: sisa percobaan dan jeda 24 jam', (tester) async {
      final uji = await _jalankan(
        tester,
        sebelum: (u) {
          _siapKuis(u);
          u.daftar.skorBerikutnya = 8;
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      await _ketuk(tester, find.text('Mulai Kuis'));
      for (var i = 1; i < kKuisJumlahSoal; i++) {
        await _ketuk(tester, find.text('Berikutnya'));
      }
      await _ketuk(tester, find.text('Selesai'));
      expect(find.textContaining('15 soal belum dijawab'), findsOneWidget);
      await _ketuk(tester, find.text('Kirim'));
      expect(find.text('Belum lulus'), findsOneWidget);
      expect(find.textContaining('masih punya 2 percobaan'), findsOneWidget);
      expect(_status(uji), VerificationStatus.draft);

      await _ketuk(tester, find.text('Kembali ke Beranda'));
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      expect(
        find.textContaining('Kuis berikutnya bisa dimulai'),
        findsOneWidget,
      );
      expect(_aktif(tester, 'Mulai Kuis'), isFalse);
    });

    testWidgets('tiga kali gagal: kuis tidak bisa dimulai lagi', (
      tester,
    ) async {
      await _jalankan(
        tester,
        sebelum: (u) {
          _siapKuis(u);
          u.daftar.kuis[_montir.id] = [
            for (final hari in [2, 4, 6])
              _gagal(Duration(days: hari), id: 'q$hari'),
          ];
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      expect(
        find.textContaining('Kesempatan kuis sudah habis'),
        findsOneWidget,
      );
      expect(_aktif(tester, 'Mulai Kuis'), isFalse);
    });

    testWidgets('waktu habis: jawaban yang ada langsung dikirim', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        sebelum: (u) {
          _siapKuis(u);
          u.daftar.sisaKuis = const Duration(seconds: 30);
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      await _ketuk(tester, find.text('Mulai Kuis'));
      await _ketuk(tester, find.text('C1'));
      // Dialog "Tinggalkan kuis?" yang terbuka ikut ditutup.
      await tester.binding.handlePopRoute();
      await _tunggu(tester);
      expect(find.text('Tinggalkan kuis?'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      await _tunggu(tester);
      expect(uji.daftar.jawabanTerakhir?.first, 2);
      expect(find.text('Tinggalkan kuis?'), findsNothing);
      expect(find.text('Selamat, kamu lulus!'), findsOneWidget);
    });

    testWidgets('jawaban gagal terkirim: tetap di soal dan bisa diulang', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        sebelum: (u) {
          _siapKuis(u);
          u.daftar.gagalKirimKuis = true;
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      await _ketuk(tester, find.text('Mulai Kuis'));
      await _isiKuis(tester);
      await _ketuk(tester, find.text('Selesai'));
      await _ketuk(tester, find.text('Kirim'));
      expect(find.text('Soal 15 dari 15'), findsOneWidget);
      uji.daftar.gagalKirimKuis = false;
      await _ketuk(tester, find.text('Selesai'));
      await _ketuk(tester, find.text('Kirim'));
      expect(find.text('Selamat, kamu lulus!'), findsOneWidget);
    });

    testWidgets('lulus tetapi pengajuan gagal terkirim: bisa dikirim lagi', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        sebelum: (u) {
          _siapKuis(u);
          u.daftar.gagalKirimPengajuan = true;
        },
      );
      await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
      await _ketuk(tester, find.text('Mulai Kuis'));
      await _isiKuis(tester);
      await _ketuk(tester, find.text('Selesai'));
      await _ketuk(tester, find.text('Kirim'));
      expect(find.text('Selamat, kamu lulus!'), findsOneWidget);
      uji.daftar.gagalKirimPengajuan = false;
      await _ketuk(tester, find.text('Lanjut Mengirim'));
      expect(find.text('Kuis sudah lulus'), findsOneWidget);
      await _ketuk(tester, find.text('Kirim Pengajuan'));
      expect(_status(uji), VerificationStatus.pendingVerification);
      expect(find.text('Menunggu Verifikasi'), findsOneWidget);
    });
  });

  group('Status pengajuan', () {
    void menunggu(_Uji u) => u.daftar.tambahContoh(dedi);

    testWidgets('disetujui saat aplikasi terbuka: notifikasi dan Beranda', (
      tester,
    ) async {
      final uji = await _jalankan(tester, profil: dedi, sebelum: menunggu);
      await _ketuk(tester, find.text('Lihat Status'));
      uji.daftar.putusanDariAdmin(dedi.id, VerificationStatus.verified);
      await _tunggu(tester);
      expect(uji.notifikasi.tampil.single, contains('sudah terverifikasi'));
      expect(find.text('Terverifikasi'), findsOneWidget);
      expect(find.textContaining('hanya layanan ringan'), findsOneWidget);
      await _ketuk(tester, find.text('Buka Beranda Mitra'));
      expect(find.text('Pendapatan'), findsWidgets);
    });

    testWidgets('perlu revisi: unggah ulang foto lalu kirim lagi', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        profil: dedi,
        sebelum: (u) {
          menunggu(u);
          u.daftar.putusanDariAdmin(
            dedi.id,
            VerificationStatus.needsRevision,
            catatan: 'Foto SIM buram.',
            ulang: {(JenisDokumen.sim, 1)},
          );
        },
      );
      await _ketuk(tester, find.text('Lihat yang Perlu Diperbaiki'));
      expect(find.text('Foto SIM buram.'), findsOneWidget);
      expect(find.text('Foto ulang'), findsOneWidget);
      expect(_aktif(tester, 'Kirim Ulang Pengajuan'), isFalse);

      await _ketuk(tester, find.text('Ubah Data Keahlian'));
      await _ketuk(tester, find.text('Keduanya'));
      await _ketuk(tester, find.text('Simpan'));
      expect(uji.daftar.isian.last['p_specialization'], ['motor', 'mobil']);

      await _ketuk(tester, find.text('SIM'));
      expect(find.text('Terunggah'), findsOneWidget);
      await _ketuk(tester, find.text('Kirim Ulang Pengajuan'));
      expect(_status(uji), VerificationStatus.pendingVerification);
      expect(find.text('Pengajuan sedang ditinjau'), findsOneWidget);
    });

    testWidgets('ditolak: alasan tampil, daftar ulang setelah 7 hari', (
      tester,
    ) async {
      void tolak(_Uji u) {
        menunggu(u);
        u.daftar.putusanDariAdmin(
          dedi.id,
          VerificationStatus.rejected,
          catatan: 'Foto hasil kerja bukan milikmu.',
        );
      }

      await _jalankan(tester, profil: dedi, sebelum: tolak);
      await _ketuk(tester, find.text('Lihat Status'));
      expect(find.text('Foto hasil kerja bukan milikmu.'), findsOneWidget);
      expect(find.textContaining('mendaftar ulang mulai'), findsOneWidget);
      expect(find.text('Daftar Ulang'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      final uji = await _jalankan(
        tester,
        profil: dedi,
        sebelum: (u) {
          tolak(u);
          u.daftar.baris[dedi.id]!['reviewed_at'] = '2026-01-01T00:00:00Z';
        },
      );
      await _ketuk(tester, find.text('Lihat Status'));
      await _ketuk(tester, find.text('Daftar Ulang'));
      expect(_status(uji), VerificationStatus.draft);
      expect(find.text('Langkah 2 dari 4'), findsOneWidget);
    });

    testWidgets('gagal memuat: bisa dicoba lagi', (tester) async {
      final uji = await _jalankan(
        tester,
        sebelum: (u) => u.daftar.gagalMuat = true,
      );
      expect(_aktif(tester, 'Lanjutkan Pendaftaran'), isFalse);
      uji.daftar.gagalMuat = false;
      await _ketuk(tester, find.text('Coba Lagi'));
      expect(_aktif(tester, 'Lanjutkan Pendaftaran'), isTrue);
    });

    testWidgets('memilih layanan sambil menunggu: hanya layanan ringan', (
      tester,
    ) async {
      await _jalankan(
        tester,
        profil: dedi,
        sebelum: (u) {
          menunggu(u);
          u.katalog.paketPerJenis[VehicleType.motor]!.add(
            const ServicePackage(
              id: 'p-berat-m',
              serviceType: ServiceType.emergency,
              vehicleType: VehicleType.motor,
              name: 'Turun mesin (motor)',
              basePrice: 500000,
              pricePerKm: 3000,
              isLight: false,
            ),
          );
        },
      );
      await _ketuk(tester, find.text('Atur Layanan'));
      expect(find.text('Layanan & Tarif'), findsOneWidget);
      expect(find.text('Terbuka setelah masa percobaan'), findsOneWidget);
    });

    testWidgets('alat demo: ulang dari Beranda Terkunci dan dari tab Akun', (
      tester,
    ) async {
      final uji = await _jalankan(
        tester,
        profil: denganStatus(_montir, VerificationStatus.pendingVerification),
        sebelum: (u) => u.daftar.tambahContoh(
          denganStatus(_montir, VerificationStatus.pendingVerification),
        ),
      );
      await _ketuk(tester, find.text('Ulangi Pendaftaran (alat demo)'));
      await _ketuk(tester, find.text('Ulangi'));
      expect(find.text('Lengkapi pendaftaranmu'), findsOneWidget);
      expect(uji.daftar.baris, isEmpty);

      uji.daftar
        ..tambahContoh(_montir)
        ..putusanDariAdmin(_montir.id, VerificationStatus.verified);
      await _tunggu(tester);
      await _ketuk(tester, find.text('Akun').last);
      await _ketuk(tester, find.text('Ulangi Pendaftaran'));
      await _ketuk(tester, find.text('Ulangi'));
      expect(find.text('Lengkapi pendaftaranmu'), findsOneWidget);
    });

    testWidgets('akun bukan demo tidak melihat alat demo', (tester) async {
      await _jalankan(tester, profil: dedi, sebelum: menunggu);
      expect(find.textContaining('alat demo'), findsNothing);
    });
  });

  group('Admin', () {
    Future<_Uji> bukaDetail(
      WidgetTester tester, {
      Profile mitra = dedi,
      bool contoh = false,
    }) async {
      final uji = await _jalankan(
        tester,
        profil: admin,
        sebelum: (u) => u.daftar.tambahContoh(
          denganStatus(mitra, VerificationStatus.pendingVerification),
          contoh: contoh,
        ),
      );
      await _ketuk(tester, find.text(mitra.fullName));
      return uji;
    }

    testWidgets('daftar per status dengan jumlahnya', (tester) async {
      await _jalankan(
        tester,
        profil: admin,
        sebelum: (u) => u.daftar.tambahContoh(dedi),
      );
      expect(find.text('Menunggu (1)'), findsOneWidget);
      expect(find.text('Kuis 13/15'), findsOneWidget);
      await _ketuk(tester, find.text('Ditolak (0)'));
      expect(find.text('Dedi Kurniawan'), findsNothing);
      expect(find.text('Tidak ada pengajuan'), findsOneWidget);
    });

    testWidgets('setujui: pemeriksaan wajib dicentang, KTP & selfie dihapus', (
      tester,
    ) async {
      final uji = await bukaDetail(tester);
      expect(find.text('•••• •••• •••• 1234'), findsOneWidget);
      expect(find.text('Kode MG-7K42'), findsOneWidget);
      await _ketuk(tester, find.text('Setujui'));
      expect(find.textContaining('Centang semua pemeriksaan'), findsOneWidget);
      for (final c in find.byType(CheckboxListTile).evaluate().toList()) {
        await _ketuk(tester, find.byWidget(c.widget));
      }
      await _ketuk(tester, find.text('Setujui'));
      await _ketuk(tester, find.widgetWithText(TextButton, 'Setujui'));
      expect(uji.daftar.keputusan.single.status, VerificationStatus.verified);
      expect(uji.daftar.fotoDihapus, ['d-ktp-1', 'd-selfie_ktp-1']);
      expect(find.text('Disetujui (1)'), findsOneWidget);
    });

    testWidgets('minta revisi: catatan wajib, foto yang ditandai dikirim', (
      tester,
    ) async {
      final uji = await bukaDetail(tester);
      await _ketuk(tester, find.text('Foto ulang').at(2)); // SIM
      await _ketuk(tester, find.text('Setujui'));
      expect(find.textContaining('Ada foto yang ditandai'), findsOneWidget);
      await _ketuk(tester, find.text('Minta Revisi'));
      expect(find.text('Tulis catatan untuk mitra dulu.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'SIM buram.');
      await tester.pump();
      expect(find.text('Tulis catatan untuk mitra dulu.'), findsNothing);
      await _ketuk(tester, find.text('Minta Revisi'));
      await _ketuk(tester, find.widgetWithText(TextButton, 'Minta Revisi'));
      final k = uji.daftar.keputusan.single;
      expect(k.status, VerificationStatus.needsRevision);
      expect(k.catatan, 'SIM buram.');
      expect(k.ulang, {'d-sim-1'});
      expect(uji.daftar.fotoDihapus, isEmpty);
      expect(find.text('Perlu Revisi (1)'), findsOneWidget);
    });

    testWidgets('tolak, foto gagal dihapus: bisa dihapus lagi dari detail', (
      tester,
    ) async {
      final uji = await bukaDetail(tester);
      uji.daftar.gagalHapus = true;
      await tester.enterText(find.byType(TextField), 'Foto bukan milikmu.');
      await _ketuk(tester, find.text('Tolak'));
      await _ketuk(tester, find.widgetWithText(TextButton, 'Tolak'));
      expect(find.textContaining('fotonya belum terhapus'), findsOneWidget);
      uji.daftar.gagalHapus = false;
      await _ketuk(tester, find.text('Ditolak (1)'));
      await _ketuk(tester, find.text('Dedi Kurniawan'));
      await _ketuk(tester, find.text('Hapus Sisa Foto'));
      expect(uji.daftar.fotoDihapus, hasLength(8));
      expect(find.text('Hapus Sisa Foto'), findsNothing);
    });

    testWidgets('data contoh dari seed: pengganti foto, bukan error', (
      tester,
    ) async {
      await bukaDetail(tester, contoh: true);
      expect(find.text('Contoh, tanpa foto'), findsNWidgets(8));
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('detail bengkel dan derek menampilkan data khususnya', (
      tester,
    ) async {
      await bukaDetail(tester, mitra: _bengkel);
      expect(find.text('Bengkel Maju Jaya'), findsOneWidget);
      expect(find.textContaining('Papan nama cocok'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await bukaDetail(tester, mitra: _derek);
      expect(find.text('Gendong (flatbed)'), findsOneWidget);
      expect(find.textContaining('Pelat truk cocok'), findsOneWidget);
    });
  });

  group('Layar 320 px dan teks 1,5× tidak meluap', () {
    const kecil = Size(320, 640);

    for (final tipe in [_montir, _bengkel, _derek]) {
      testWidgets('mitra ${tipe.partnerType!.label}', (tester) async {
        await _jalankan(
          tester,
          profil: tipe,
          ukuran: kecil,
          skalaTeks: 1.5,
          tema: Brightness.dark,
          sebelum: (u) {
            u.daftar.tambahContoh(tipe);
            u.daftar.baris['u-dedi']!
              ..['submitted_at'] = null
              ..['quiz_passed'] = false
              ..['nik_last4'] = null;
            u.daftar.kuis.clear();
          },
        );
        await _ketuk(tester, find.text('Lanjutkan Pendaftaran'));
        await tester.scrollUntilVisible(
          find.byType(TextField),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(find.byType(TextField), '1234');
        await _ketuk(tester, find.text('Lanjut'));
        expect(find.text('Lanjut ke Kuis'), findsOneWidget);
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -300));
          await tester.pump();
        }
        await _ketuk(tester, find.text('Lanjut ke Kuis'));
        await tester.drag(find.byType(ListView).last, const Offset(0, -900));
        await _ketuk(tester, find.text('Mulai Kuis'));
        await _ketuk(tester, find.text('D1'));
        for (var i = 1; i < kKuisJumlahSoal; i++) {
          await _ketuk(tester, find.text('Berikutnya'));
        }
        await _ketuk(tester, find.text('Selesai'));
        await _ketuk(tester, find.text('Kirim'));
        await _ketuk(tester, find.text('Lihat Status Pengajuan'));
        expect(find.text('Menunggu Verifikasi'), findsOneWidget);
      });

      testWidgets('admin memeriksa ${tipe.partnerType!.label}', (tester) async {
        await _jalankan(
          tester,
          profil: admin,
          ukuran: kecil,
          skalaTeks: 1.5,
          sebelum: (u) => u.daftar.tambahContoh(
            denganStatus(tipe, VerificationStatus.pendingVerification),
          ),
        );
        await _ketuk(tester, find.text(tipe.fullName));
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -300));
          await tester.pump();
        }
        expect(find.text('Catatan untuk mitra'), findsOneWidget);
      });
    }

    testWidgets('perlu revisi', (tester) async {
      await _jalankan(
        tester,
        profil: dedi,
        ukuran: kecil,
        skalaTeks: 1.5,
        sebelum: (u) {
          u.daftar
            ..tambahContoh(dedi)
            ..putusanDariAdmin(
              dedi.id,
              VerificationStatus.needsRevision,
              catatan: 'Foto SIM buram.',
              ulang: {(JenisDokumen.sim, 1), (JenisDokumen.selfieKtp, 1)},
            );
        },
      );
      await _ketuk(tester, find.text('Lihat yang Perlu Diperbaiki'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await _tunggu(tester);
      expect(find.text('Kirim Ulang Pengajuan'), findsOneWidget);
    });
  });
}
