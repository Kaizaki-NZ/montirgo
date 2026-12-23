// Lapisan services dengan SupabaseClient asli dan server tiruan yang mengenal
// supabase/schema.sql. Salah nama tabel, kolom, fungsi, atau parameter, dan
// model yang membaca kolom yang tidak ada, gagal di sini.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/constants.dart';
import 'package:montirgo/core/estimasi.dart';
import 'package:montirgo/core/pesan_error.dart';
import 'package:montirgo/models/alamat_tersimpan.dart';
import 'package:montirgo/models/dealer.dart';
import 'package:montirgo/models/kontak_darurat.dart';
import 'package:montirgo/models/mitra_terdekat.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/pengajuan_mitra.dart';
import 'package:montirgo/models/permintaan_darurat.dart';
import 'package:montirgo/models/permintaan_derek.dart';
import 'package:montirgo/models/permintaan_servis.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/services/auth_service.dart';
import 'package:montirgo/services/catalog_service.dart';
import 'package:montirgo/services/chat_service.dart';
import 'package:montirgo/services/data_pribadi_service.dart';
import 'package:montirgo/services/dealer_service.dart';
import 'package:montirgo/services/favorit_service.dart';
import 'package:montirgo/services/mitra_service.dart';
import 'package:montirgo/services/order_service.dart';
import 'package:montirgo/services/pendaftaran_service.dart';
import 'package:montirgo/services/profile_service.dart';
import 'package:montirgo/services/sesi_terenkripsi.dart';
import 'package:montirgo/services/vehicle_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'server_tiruan.dart';

const _titik = LatLng(-7.7956, 110.3695);
const _tujuan = LatLng(-7.7600, 110.3800);
final _foto = Uint8List.fromList([1, 2, 3]);
final _jadwal = DateTime(2026, 12, 25, 10);

const _paket = ServicePackage(
  id: idTiruan,
  serviceType: ServiceType.emergency,
  vehicleType: VehicleType.motor,
  name: 'Ban bocor (motor)',
  basePrice: 25000,
  pricePerKm: 3000,
);
const _beat = Vehicle(
  id: idTiruan,
  type: VehicleType.motor,
  brand: 'Honda',
  model: 'Beat',
  plateNumber: 'AB 1234 XY',
);

void main() {
  late ServerTiruan server;

  setUp(() async {
    server = ServerTiruan();
    await server.masuk();
  });

  tearDown(() async {
    expect(server.masalah, isEmpty);
    await server.client.dispose();
  });

  Map<String, dynamic> badan(String akhiran) =>
      ServerTiruan.badan(server.terakhir(akhiran));

  group('OrderService', () {
    late OrderService s;
    setUp(() => s = OrderService(server.client));

    test('membuat Darurat: foto diunggah ke folder pesanannya', () async {
      final hasil = await s.buatDarurat(
        PermintaanDarurat(
          lokasi: _titik,
          jenisKendaraan: VehicleType.motor,
          paket: _paket,
          estimasi: const EstimasiDarurat(
            hargaPaket: 25000,
            tarifPerKm: 3000,
            jarakKm: 1.64,
          ),
          alamat: 'Jl. Malioboro',
          kendaraan: _beat,
          foto: _foto,
        ),
        customerId: idTiruan,
        metode: PaymentMethod.digital,
      );
      expect(hasil.fotoGagal, isFalse);
      expect(hasil.order.relasi.namaMitra, isNotNull);
      final isi = badan('/orders');
      expect(isi['service_type'], 'emergency');
      expect(isi['distance_km'], 1.6);
      expect(isi['payment_method'], 'digital');
      expect(isi['issue_photo_path'], '${isi['id']}/issue-1.jpg');
      expect(
        server.permintaan.last.url.path,
        endsWith('/order-photos/${isi['issue_photo_path']}'),
      );
    });

    test('membuat Derek, Servis Berkala, dan Cari Lagi', () async {
      final derek = await s.buatDerek(
        PermintaanDerek(
          jemput: _titik,
          tujuan: _tujuan,
          paket: _paket,
          estimasi: EstimasiDerek(
            tarifDasar: 150000,
            tarifPerKm: 15000,
            jarakKm: 3.1,
          ),
          asalOrderId: idTiruan,
        ),
        customerId: idTiruan,
        metode: PaymentMethod.cash,
      );
      expect(badan('/orders')['dropoff_lat'], _tujuan.latitude);
      expect(badan('/orders')['escalated_from_order_id'], idTiruan);

      await s.buatServis(
        PermintaanServis(
          lokasi: _titik,
          kendaraan: _beat,
          paket: _paket,
          jadwal: _jadwal,
          mitra: const MitraTerdekat(
            id: idTiruan,
            nama: 'Budi',
            tipe: PartnerType.montir,
            jarakKm: 1.2,
          ),
          estimasi: 70000,
        ),
        customerId: idTiruan,
        metode: PaymentMethod.cash,
      );
      expect(badan('/orders')['partner_id'], idTiruan);
      expect(
        badan('/orders')['scheduled_at'],
        _jadwal.toUtc().toIso8601String(),
      );

      await s.pesanUlang(derek);
      expect(badan('/orders')['service_type'], derek.serviceType.name);
    });

    test('semua daftar terbaca dan disaring dengan benar', () async {
      expect(await s.daftarAktif(), hasLength(1));
      expect(await s.servisTerbaru(), isNotNull);
      expect(await s.riwayatTerakhir(), isNotNull);
      expect(await s.belumDibayar(), isNotNull);
      expect(await s.daftarPelanggan(idTiruan), hasLength(1));
      expect(await s.permintaanServis(idTiruan), hasLength(1));
      expect(await s.aktifMitra(idTiruan), hasLength(1));
      expect(await s.daftarMitra(idTiruan), hasLength(1));
      expect(await s.derekLanjutan(idTiruan), isNotNull);
      expect((await s.ambil(idTiruan)).id, idTiruan);

      expect(await s.orderTerbuka(), hasLength(1));
      final saring = server.terakhir('/orders').url.queryParameters;
      expect(saring['status'], 'eq.searching');
      expect(saring['partner_id'], 'is.null');
    });

    test('perubahan status, derek, dan harga lewat fungsi database', () async {
      await s.terima(idTiruan);
      await s.ubahStatus(
        idTiruan,
        OrderStatus.completed,
        hargaFinal: 45000,
        pathBukti: '$idTiruan/proof-1.jpg',
        odometerKm: 12000,
      );
      expect(badan('/update_order_status')['p_new_status'], 'completed');

      await s.sarankanDerek(idTiruan, alasan: 'Mesin rusak', tujuan: _tujuan);
      await s.jawabDerek(idTiruan, setuju: true);
      expect(badan('/respond_towing')['p_agree'], isTrue);

      server.isi['orders.price_status'] = 'pending';
      server.isi['orders.status'] = 'in_progress';
      final diajukan = await s.ajukanHarga(
        idTiruan,
        harga: 200000,
        alasan: 'Ganti aki',
      );
      expect(diajukan.menungguJawabanHarga, isTrue);
      expect(badan('/propose_price')['p_price'], 200000);
      await s.jawabHarga(idTiruan, setuju: false);
      expect(badan('/respond_price')['p_agree'], isFalse);

      await s.batalkan(idTiruan, catatan: 'Salah pesan');
      await s.bayar(idTiruan, PaymentMethod.digital);
      expect(badan('/pay_order')['p_method'], 'digital');
    });

    test('foto, posisi, ulasan, dan mitra terdekat', () async {
      expect(
        await s.unggahBukti(idTiruan, _foto),
        startsWith('$idTiruan/proof-'),
      );
      expect(await s.urlFoto('$idTiruan/proof-1.jpg'), contains('token='));
      await s.kirimPosisi(idTiruan, idTiruan, _titik);
      await s.kirimUlasan(await s.ambil(idTiruan), 5, '  ');
      expect(badan('/reviews')['comment'], isNull);
      expect(
        await s.jarakMitraTerdekat(_titik, VehicleType.motor, idTiruan),
        1.5,
      );
      server.jawaban['nearby_partners'] = (_) => const <Object>[];
      expect(
        await s.jarakMitraTerdekat(_titik, VehicleType.motor, idTiruan),
        isNull,
      );
      expect(await s.pindahkanMitraDemo(_titik), 1);
    });
  });

  group('AuthService', () {
    late AuthService s;
    setUp(() => s = AuthService(server.client));

    test('Daftar mengirim peran, HP bersih, dan persetujuan', () async {
      final langsung = await s.daftar(
        email: ' agus@montirgo.test ',
        kataSandi: 'rahasia123',
        namaLengkap: ' Agus Pratama ',
        noHp: '0812-3456 7890',
        peran: UserRole.partner,
        tipeMitra: PartnerType.towing,
      );
      expect(langsung, isTrue);
      final isi = badan('/signup');
      expect(isi['email'], 'agus@montirgo.test');
      expect(isi['data'], {
        'full_name': 'Agus Pratama',
        'phone': '081234567890',
        'consent_version': kVersiKebijakan,
        'role': 'partner',
        'partner_type': 'towing',
      });
    });

    test('lupa sandi memakai tautan aplikasi, lalu sandi diganti', () async {
      await s.kirimTautanSandi(' rina@montirgo.test ');
      final r = server.terakhir('/recover');
      expect(r.url.queryParameters['redirect_to'], AuthService.tautanAplikasi);
      expect(ServerTiruan.badan(r)['email'], 'rina@montirgo.test');
      await s.gantiSandi('sandi-baru-1');
      expect(badan('/user')['password'], 'sandi-baru-1');
    });

    test('hapus akun: foto dulu, lalu akunnya, lalu keluar', () async {
      server.jawaban['delete_account_blocker'] = (_) => null;
      server.jawaban['storage:partner-docs:list'] = (_) => [
        {
          'name': 'ktp-1.jpg',
          'id': idTiruan,
          'updated_at': null,
          'created_at': null,
          'last_accessed_at': null,
          'metadata': null,
        },
      ];
      server.isi['orders.issue_photo_path'] = 'o1/issue-1.jpg';
      server.isi['messages.photo_path'] = 'o1/chat-1.jpg';
      await s.hapusAkun();

      final hapus = [
        for (final r in server.permintaan)
          if (r.method == 'DELETE') (jsonDecode(r.body) as Map)['prefixes'],
      ];
      expect(hapus, [
        ['o1/issue-1.jpg', 'o1/chat-1.jpg'],
        ['$idTiruan/ktp-1.jpg'],
      ]);
      final urutan = [for (final r in server.permintaan) r.url.path];
      expect(
        urutan.indexWhere((p) => p.endsWith('/delete_my_account')),
        greaterThan(urutan.lastIndexWhere((p) => p.contains('/object/'))),
      );
      expect(s.userIdSaatIni, isNull);
    });

    test(
      'hapus akun ditolak: alasannya tampil, tidak ada yang dihapus',
      () async {
        const alasan = 'Masih ada pesanan berjalan.';
        server.jawaban['delete_account_blocker'] = (_) => alasan;
        await expectLater(
          s.hapusAkun(),
          throwsA(predicate((e) => pesanError(e!) == alasan)),
        );
        expect(server.permintaan.where((r) => r.method == 'DELETE'), isEmpty);
        expect(s.userIdSaatIni, idTiruan);
      },
    );

    test('keluar, dan profil dibaca', () async {
      server.isi['profiles.role'] = 'partner';
      final profil = await ProfileService(server.client).ambil(idTiruan);
      expect(profil.partnerType, PartnerType.montir);
      await s.keluar();
      expect(s.userIdSaatIni, isNull);
    });
  });

  test('ChatService: kirim, foto, tandai dibaca, belum dibaca', () async {
    final s = ChatService(server.client);
    final pesan = await s.kirim(id: idTiruan, orderId: idTiruan, isi: 'Halo');
    expect(pesan.orderId, idTiruan);
    expect(await s.unggahFoto(idTiruan, 'x', _foto), '$idTiruan/chat-x.jpg');
    await s.tandaiDibaca(idTiruan);
    expect((await s.belumDibaca(idTiruan)).single.namaPengirim, 'teks');
  });

  test('VehicleService: garasi, pengingat, tambah, ubah, hapus', () async {
    final s = VehicleService(server.client);
    server.isi['orders.odometer_km'] = 9000;
    final beat = (await s.milikSaya()).single;
    expect(beat.odometerTerakhir, 9000);
    expect(beat.catatanServis, hasLength(1));
    const data = DataKendaraan(
      type: VehicleType.motor,
      brand: 'Honda',
      model: 'Beat',
      plateNumber: 'AB 1234 XY',
      isPrimary: true,
    );
    await s.tambah(data);
    await s.ubah(idTiruan, data);
    await s.simpanServisTerakhir(
      idTiruan,
      km: 9000,
      tanggal: _jadwal,
      paketId: idTiruan,
    );
    expect(badan('/set_last_service')['p_date'], '2026-12-25');
    await s.hapus(idTiruan);
  });

  test('CatalogService dan FavoritService', () async {
    final katalog = CatalogService(server.client);
    expect(await katalog.semuaPaket(), hasLength(1));
    final derek = await katalog.estimasiDerek(
      VehicleType.motor,
      _titik,
      _tujuan,
    );
    expect(derek.tarifDasar, 1);
    final favorit = FavoritService(server.client);
    expect((await favorit.daftar()).single.tersedia, isTrue);
    await favorit.ubah(idTiruan, favorit: true);
  });

  test(
    'DataPribadiService: simpan baru, ubah, dan yang sudah dihapus',
    () async {
      final s = DataPribadiService(server.client);
      expect(await s.daftarAlamat(), hasLength(1));
      expect(await s.daftarKontak(), hasLength(1));
      const rumah = AlamatTersimpan(id: '', label: 'Rumah', titik: _titik);
      await s.simpanAlamat(rumah);
      expect(server.permintaan.last.method, 'POST');
      const ibu = KontakDarurat(id: idTiruan, nama: 'Ibu', hp: '081234567890');
      await s.simpanKontak(ibu);
      expect(server.permintaan.last.method, 'PATCH');
      server.jawaban['emergency_contacts:PATCH'] = (_) => const <Object>[];
      await expectLater(
        s.simpanKontak(ibu),
        throwsA(isA<PostgrestException>()),
      );
      await s.hapusAlamat(idTiruan);
      await s.hapusKontak(idTiruan);
    },
  );

  test('MitraService: online, posisi, dan layanan', () async {
    final s = MitraService(server.client);
    await s.aturOnline(idTiruan, online: true);
    await s.kirimPresence(idTiruan, _titik);
    expect(await s.layananSaya(idTiruan), {idTiruan});
    await s.simpanLayanan(
      idTiruan,
      paket: {idTiruan},
      radiusKm: 10,
      kendaraan: {VehicleType.motor},
    );
    expect(badan('/profiles')['vehicle_types'], ['motor']);
  });

  test('DealerService: cari, booking, ubah, batal, lanjut', () async {
    final s = DealerService(server.client);
    final dealer = (await s.terdekat(idTiruan, _titik)).single;
    expect((await s.slot(dealer.id, _jadwal)).single.penuh, isTrue);
    expect(badan('/dealer_slots')['p_date'], '2026-12-25');
    await s.buat(
      PermintaanDealer(
        dealer: dealer,
        kendaraan: _beat,
        mode: ModeDealer.keRumah,
        gratis: false,
        jadwal: _jadwal,
        lokasi: _titik,
      ),
    );
    expect(badan('/create_dealer_booking')['p_visit_lat'], _titik.latitude);
    await s.ubahJadwal(idTiruan, _jadwal);
    await s.batalkan(idTiruan, 'Ada urusan');
    await s.lanjutkan(idTiruan, odometerKm: 9000);
    expect(await s.daftar(), hasLength(1));
    expect(await s.berjalan(), hasLength(1));
  });

  test('PendaftaranService: mitra dan admin', () async {
    server.isi['partner_documents.doc_type'] = 'ktp';
    final s = PendaftaranService(server.client);
    final pengajuan = (await s.ambil(idTiruan))!;
    expect(pengajuan.dokumen.single.jenis, JenisDokumen.ktp);
    await s.simpan(
      const IsianPengajuan(
        nikAkhir: '1234',
        setuju: true,
        spesialisasi: {VehicleType.motor},
        pengalaman: 3,
        alat: {'obeng'},
        namaReferensi: 'a',
        hpReferensi: 'b',
        namaBengkel: 'c',
        alamatBengkel: 'd',
        latBengkel: 1,
        lngBengkel: 2,
        namaMekanik: 'e',
        jenisDerek: 'flatbed',
        kapasitasDerek: 2000,
      ),
    );
    await s.unggah(idTiruan, (JenisDokumen.ktp, 1), _foto);
    expect(badan('/save_document')['p_path'], startsWith('$idTiruan/ktp-'));

    server.jawaban['start_quiz'] = (_) => {
      'attempt_id': idTiruan,
      'seconds_left': 600,
      'questions': [
        {
          'question': 'Tekanan ban?',
          'options': ['A', 'B'],
        },
      ],
    };
    expect((await s.mulaiKuis()).soal, hasLength(1));
    await s.kirimKuis(idTiruan, [0, null]);
    await s.kirimPengajuan();
    await s.daftarUlang();
    await s.ulangiDemo(pengajuan);

    final semua = await s.semuaPengajuan();
    expect(semua.single.kuis, hasLength(1));
    await s.putuskan(
      idTiruan,
      VerificationStatus.needsRevision,
      catatan: 'Foto buram',
      perluUlang: {idTiruan},
    );
    expect(badan('/review_application')['p_decision'], 'needs_revision');
    await s.hapusFoto(pengajuan.dokumen);
    await s.unduhFoto('$idTiruan/ktp-1.jpg');
  });

  group('SesiTerenkripsi', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const kanal = MethodChannel('montirgo/brankas');
    const kunciLama = 'sb-contoh-auth-token';
    String? brankas;

    void pasang({bool rusak = false}) => TestDefaultBinaryMessengerBinding
        .instance
        .defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (panggilan) async {
          if (rusak) throw PlatformException(code: 'brankas');
          switch (panggilan.method) {
            case 'baca':
              return brankas;
            case 'tulis':
              brankas = panggilan.arguments as String;
            case 'hapus':
              brankas = null;
          }
          return null;
        });

    Future<(SesiTerenkripsi, SharedPreferences)> buat([
      Map<String, Object> awal = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(awal);
      final prefs = await SharedPreferences.getInstance();
      final sesi = SesiTerenkripsi(
        prefs,
        supabaseUrl: 'https://contoh.supabase.co',
      );
      await sesi.initialize();
      return (sesi, prefs);
    }

    setUp(() => brankas = null);

    test('sesi lama dipindah dan salinan teks biasanya dihapus', () async {
      pasang();
      final (sesi, prefs) = await buat({kunciLama: '{"sesi":1}'});
      expect(await sesi.accessToken(), '{"sesi":1}');
      expect(brankas, '{"sesi":1}');
      expect(prefs.getString(kunciLama), isNull);

      final (dibukaLagi, _) = await buat();
      expect(await dibukaLagi.hasAccessToken(), isTrue);
      await dibukaLagi.removePersistedSession();
      expect(brankas, isNull);
      expect(await dibukaLagi.hasAccessToken(), isFalse);
    });

    test(
      'Keystore rusak: aplikasi tetap terbuka, tinggal masuk lagi',
      () async {
        pasang(rusak: true);
        final (sesi, _) = await buat();
        expect(await sesi.hasAccessToken(), isFalse);
        await sesi.persistSession('baru');
        expect(await sesi.accessToken(), 'baru');
      },
    );
  });
}
