import 'dart:async';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/aliran.dart';
import '../core/uuid.dart';
import '../models/mitra_terdekat.dart';
import '../models/order.dart';
import '../models/permintaan_darurat.dart';
import '../models/permintaan_derek.dart';
import '../models/permintaan_servis.dart';
import '../models/service_package.dart';
import '../models/vehicle.dart';

/// Hasil membuat pesanan. [fotoGagal] = pesanan tersimpan, tapi foto kendala
/// gagal diunggah (pesanan tetap dicarikan montir).
class HasilPesan {
  const HasilPesan(this.order, {this.fotoGagal = false});

  final Order order;
  final bool fotoGagal;
}

/// Pesanan (tabel orders). Aplikasi hanya boleh INSERT; semua perubahan
/// status lewat RPC di database (desain teknis 3.4).
class OrderService {
  OrderService(this._client);

  final SupabaseClient _client;

  static const _bucketFoto = 'order-photos';
  static const _statusAktif = [
    'searching',
    'accepted',
    'on_the_way',
    'in_progress',
  ];

  /// Kolom pesanan + paket, kendaraan, pelanggan, mitra, dan ulasan. RLS
  /// menyaring embed: mis. mitra belum melihat pelanggan sebelum menerima.
  /// Tabel profiles dirujuk dua kali, jadi nama foreign key-nya disebut.
  static const _kolom =
      '*, service_catalog(name, vehicle_type), '
      'vehicles(brand, model, plate_number), '
      'pelanggan:profiles!orders_customer_id_fkey(full_name, phone), '
      'mitra:profiles!orders_partner_id_fkey(full_name, phone, rating_avg, partner_type), '
      'reviews(id)';

  /// Membuat pesanan Darurat berstatus `searching`. Trigger database mengisi
  /// status dan batas waktu pencarian (3 menit), jadi nilai dari aplikasi
  /// untuk kolom itu diabaikan.
  ///
  /// [metode] dipilih pelanggan sebelum memesan; untuk Digital, database
  /// langsung menahan dana sebesar estimasi (simulasi).
  Future<HasilPesan> buatDarurat(
    PermintaanDarurat p, {
    required String customerId,
    required PaymentMethod metode,
  }) {
    return _sisip({
      'customer_id': customerId,
      'vehicle_id': p.kendaraan?.id,
      'service_type': ServiceType.emergency.name,
      'package_id': p.paket.id,
      'pickup_lat': p.lokasi.latitude,
      'pickup_lng': p.lokasi.longitude,
      'pickup_address': p.alamat,
      'issue_category': p.paket.namaKendala,
      'issue_description': p.catatan,
      'distance_km': p.estimasi.jarakKm == null
          ? null
          : double.parse(p.estimasi.jarakKm!.toStringAsFixed(1)),
      'estimated_price': p.estimasi.total,
      'payment_method': metode.name,
    }, p.foto);
  }

  /// Membuat pesanan Derek berstatus `searching` (batas 3 menit). Hanya mitra
  /// bertipe derek yang bisa melihatnya.
  Future<Order> buatDerek(
    PermintaanDerek p, {
    required String customerId,
    required PaymentMethod metode,
  }) async {
    final hasil = await _sisip({
      'customer_id': customerId,
      'vehicle_id': p.kendaraan?.id,
      'service_type': ServiceType.towing.name,
      'package_id': p.paket.id,
      'pickup_lat': p.jemput.latitude,
      'pickup_lng': p.jemput.longitude,
      'pickup_address': p.alamatJemput,
      'dropoff_lat': p.tujuan.latitude,
      'dropoff_lng': p.tujuan.longitude,
      'dropoff_address': p.alamatTujuan,
      'distance_km': p.estimasi.jarakKm,
      'estimated_price': p.estimasi.total,
      'payment_method': metode.name,
      'escalated_from_order_id': p.asalOrderId,
    }, null);
    return hasil.order;
  }

  /// Membuat pesanan Servis Berkala untuk satu mitra pilihan. Database memberi
  /// mitra itu 2 jam untuk menjawab.
  Future<Order> buatServis(
    PermintaanServis p, {
    required String customerId,
    required PaymentMethod metode,
  }) async {
    final hasil = await _sisip({
      'customer_id': customerId,
      'partner_id': p.mitra.id,
      'vehicle_id': p.kendaraan.id,
      'service_type': ServiceType.routine.name,
      'package_id': p.paket.id,
      'scheduled_at': p.jadwal.toUtc().toIso8601String(),
      'pickup_lat': p.lokasi.latitude,
      'pickup_lng': p.lokasi.longitude,
      'pickup_address': p.alamat,
      'distance_km': p.mitra.jarakKm,
      'estimated_price': p.estimasi,
      'payment_method': metode.name,
    }, null);
    return hasil.order;
  }

  /// "Cari Lagi" setelah tidak ditemukan: pesanan baru dengan isian yang sama.
  /// Foto lama ada di folder pesanan lama, jadi diunggah ulang bila masih ada.
  Future<HasilPesan> pesanUlang(Order lama, {Uint8List? foto}) {
    return _sisip({
      'customer_id': lama.customerId,
      'vehicle_id': lama.vehicleId,
      'service_type': lama.serviceType.name,
      'package_id': lama.packageId,
      'pickup_lat': lama.pickupLat,
      'pickup_lng': lama.pickupLng,
      'pickup_address': lama.pickupAddress,
      'dropoff_lat': lama.dropoffLat,
      'dropoff_lng': lama.dropoffLng,
      'dropoff_address': lama.dropoffAddress,
      'issue_category': lama.issueCategory,
      'issue_description': lama.issueDescription,
      'distance_km': lama.distanceKm,
      'estimated_price': lama.estimatedPrice,
      'payment_method': (lama.paymentMethod ?? PaymentMethod.cash).name,
      'escalated_from_order_id': lama.asalDerekId,
    }, foto);
  }

  Future<HasilPesan> _sisip(Map<String, dynamic> isi, Uint8List? foto) async {
    final id = uuidV4();
    final pathFoto = foto == null ? null : '$id/issue-1.jpg';

    final baris = await _client
        .from('orders')
        .insert({...isi, 'id': id, 'issue_photo_path': pathFoto})
        .select(_kolom)
        .single();
    final order = Order.fromMap(baris);

    // Foto diunggah setelah pesanan ada, karena kebijakan storage memeriksa
    // bahwa folder {order_id} milik pesanan si pengunggah.
    if (pathFoto != null) {
      try {
        await _client.storage
            .from(_bucketFoto)
            .uploadBinary(
              pathFoto,
              foto!,
              fileOptions: const FileOptions(contentType: 'image/jpeg'),
            );
      } catch (_) {
        return HasilPesan(order, fotoGagal: true);
      }
    }
    return HasilPesan(order);
  }

  /// Perubahan satu pesanan secara realtime (mis. diterima mitra).
  Stream<Order> pantau(String orderId) => aliranAwet(
    () => _client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', orderId)
        .where((baris) => baris.isNotEmpty)
        .map((baris) => Order.fromMap(baris.first)),
  );

  Future<Order> ambil(String orderId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('id', orderId)
        .single();
    return Order.fromMap(baris);
  }

  /// Semua pesanan pelanggan yang masih berjalan, terbaru dulu. Bisa lebih
  /// dari satu: Servis Berkala terjadwal + Darurat.
  Future<List<Order>> daftarAktif() async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .inFilter('status', _statusAktif)
        .order('created_at', ascending: false)
        .limit(20);
    return baris.map(Order.fromMap).toList();
  }

  /// Servis Berkala yang terakhir dibuat pelanggan, apa pun statusnya.
  Future<Order?> servisTerbaru() async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('service_type', 'routine')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return baris == null ? null : Order.fromMap(baris);
  }

  /// Pesanan selesai terbaru, untuk bagian Riwayat Terakhir di Beranda.
  Future<Order?> riwayatTerakhir() async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('status', 'completed')
        .order('completed_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return baris == null ? null : Order.fromMap(baris);
  }

  /// Pesanan selesai yang belum lunas (terbaru): kekurangan dana digital, atau
  /// pesanan lama tanpa metode bayar. Beranda mengajak pelanggan melunasinya.
  Future<Order?> belumDibayar() async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('status', 'completed')
        .neq('payment_status', 'paid')
        .order('completed_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return baris == null ? null : Order.fromMap(baris);
  }

  /// Riwayat pesanan pelanggan (tab Pesanan), terbaru dulu.
  Future<List<Order>> daftarPelanggan(String customerId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('customer_id', customerId)
        .order('created_at', ascending: false)
        .limit(50);
    return baris.map(Order.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Sisi mitra
  // ---------------------------------------------------------------------------

  /// Order Darurat/Derek yang sedang mencari mitra. RLS hanya menampilkan
  /// order yang cocok dengan tipe mitra, dan hanya bila mitra online.
  Future<List<Order>> orderTerbuka() async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('status', 'searching')
        .isFilter('partner_id', null)
        .gt('search_expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: true);
    return baris.map(Order.fromMap).toList();
  }

  /// Permintaan Servis Berkala yang ditujukan ke mitra ini dan belum dijawab.
  /// Terbaca walau mitra sedang offline, karena ia yang dipilih pelanggan.
  Future<List<Order>> permintaanServis(String partnerId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('status', 'searching')
        .eq('partner_id', partnerId)
        .gt('search_expires_at', DateTime.now().toUtc().toIso8601String())
        .order('scheduled_at', ascending: true);
    return baris.map(Order.fromMap).toList();
  }

  /// Memberi tahu setiap kali tabel orders berubah (realtime). Mitra lalu
  /// memuat ulang daftar order masuk; RLS tetap menyaring isinya.
  Stream<void> perubahanOrder() => perubahanTabel(_client, 'orders');

  /// Order yang sudah diterima mitra ini dan belum selesai, terbaru dulu.
  /// Servis Berkala terjadwal ikut di sini.
  Future<List<Order>> aktifMitra(String partnerId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('partner_id', partnerId)
        .inFilter('status', ['accepted', 'on_the_way', 'in_progress'])
        .order('accepted_at', ascending: false);
    return baris.map(Order.fromMap).toList();
  }

  /// Riwayat order mitra (tab Order & Pendapatan), terbaru dulu.
  Future<List<Order>> daftarMitra(String partnerId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('partner_id', partnerId)
        .order('created_at', ascending: false)
        .limit(100);
    return baris.map(Order.fromMap).toList();
  }

  /// RPC accept_order: atomik, mitra pertama yang menekan Terima menang.
  /// Gagal dengan "Order sudah diambil mitra lain." bila kalah cepat.
  Future<Order> terima(String orderId) async {
    await _client.rpc('accept_order', params: {'p_order_id': orderId});
    return ambil(orderId); // dengan nama & HP pelanggan yang kini terbaca
  }

  /// RPC update_order_status: accepted → on_the_way → in_progress → completed.
  Future<Order> ubahStatus(
    String orderId,
    OrderStatus status, {
    int? hargaFinal,
    String? pathBukti,
    int? odometerKm,
  }) async {
    final baris = await _client.rpc(
      'update_order_status',
      params: {
        'p_order_id': orderId,
        'p_new_status': status.nilaiDb,
        'p_final_price': hargaFinal,
        'p_proof_photo_path': pathBukti,
        'p_odometer_km': odometerKm,
      },
    );
    return Order.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// RPC request_towing: montir menyarankan derek, menunggu jawaban pelanggan.
  Future<Order> sarankanDerek(
    String orderId, {
    required String alasan,
    required LatLng tujuan,
    String? alamatTujuan,
  }) async {
    final baris = await _client.rpc(
      'request_towing',
      params: {
        'p_order_id': orderId,
        'p_reason': alasan,
        'p_lat': tujuan.latitude,
        'p_lng': tujuan.longitude,
        'p_address': alamatTujuan,
      },
    );
    return Order.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// RPC respond_towing: pelanggan setuju/menolak, atau montir menarik
  /// sarannya kembali (setuju = false).
  Future<Order> jawabDerek(String orderId, {required bool setuju}) async {
    final baris = await _client.rpc(
      'respond_towing',
      params: {'p_order_id': orderId, 'p_agree': setuju},
    );
    return Order.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// RPC propose_price: mitra meminta persetujuan untuk harga yang jauh di atas
  /// estimasi.
  Future<Order> ajukanHarga(
    String orderId, {
    required int harga,
    required String alasan,
  }) async {
    final baris = await _client.rpc(
      'propose_price',
      params: {'p_order_id': orderId, 'p_price': harga, 'p_reason': alasan},
    );
    return Order.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// RPC respond_price: pelanggan setuju/menolak, atau mitra menarik ajuannya
  /// kembali (setuju = false).
  Future<Order> jawabHarga(String orderId, {required bool setuju}) async {
    final baris = await _client.rpc(
      'respond_price',
      params: {'p_order_id': orderId, 'p_agree': setuju},
    );
    return Order.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// Pesanan Derek lanjutan dari order montir [orderId] yang tidak batal.
  Future<Order?> derekLanjutan(String orderId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('escalated_from_order_id', orderId)
        .neq('status', 'cancelled')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return baris == null ? null : Order.fromMap(baris);
  }

  /// Mengunggah foto bukti pekerjaan. Nama file unik supaya tidak perlu
  /// izin menimpa (policy storage hanya mengizinkan insert).
  Future<String> unggahBukti(String orderId, Uint8List foto) async {
    final path = '$orderId/proof-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _client.storage
        .from(_bucketFoto)
        .uploadBinary(
          path,
          foto,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return path;
  }

  /// URL sementara (1 jam) untuk foto di bucket privat order-photos.
  Future<String> urlFoto(String path) =>
      _client.storage.from(_bucketFoto).createSignedUrl(path, 3600);

  /// Mitra mengirim posisinya selama menangani order (partner_locations).
  Future<void> kirimPosisi(
    String orderId,
    String partnerId,
    LatLng posisi,
  ) async {
    await _client.from('partner_locations').upsert({
      'order_id': orderId,
      'partner_id': partnerId,
      'lat': posisi.latitude,
      'lng': posisi.longitude,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Posisi mitra untuk satu order, realtime. Null sebelum mitra berangkat.
  Stream<LatLng?> pantauPosisiMitra(String orderId) => aliranAwet(
    () => _client
        .from('partner_locations')
        .stream(primaryKey: ['order_id'])
        .eq('order_id', orderId)
        .map(
          (baris) => baris.isEmpty
              ? null
              : LatLng(
                  (baris.first['lat'] as num).toDouble(),
                  (baris.first['lng'] as num).toDouble(),
                ),
        ),
  );

  // ---------------------------------------------------------------------------
  // Selesai: bayar (simulasi) & ulasan
  // ---------------------------------------------------------------------------

  Future<Order> bayar(String orderId, PaymentMethod metode) async {
    await _client.rpc(
      'pay_order',
      params: {'p_order_id': orderId, 'p_method': metode.name},
    );
    return ambil(orderId);
  }

  /// Satu ulasan per order selesai; trigger database memperbarui rating mitra.
  Future<void> kirimUlasan(Order order, int rating, String? komentar) async {
    final teks = komentar?.trim();
    await _client.from('reviews').insert({
      'order_id': order.id,
      'customer_id': order.customerId,
      'partner_id': order.partnerId,
      'rating': rating,
      'comment': (teks == null || teks.isEmpty) ? null : teks,
    });
  }

  /// Membatalkan lewat RPC cancel_order. Bila waktu pencarian sudah habis,
  /// database mencatat alasan `no_partner` dan [catatan] boleh kosong;
  /// selain itu catatan wajib diisi.
  Future<Order> batalkan(String orderId, {String? catatan}) async {
    final baris = await _client.rpc(
      'cancel_order',
      params: {'p_order_id': orderId, 'p_note': catatan},
    );
    return Order.fromMap(Map<String, dynamic>.from(baris as Map));
  }

  /// Estimasi jarak (km, sudah × faktor jalan) ke mitra online terdekat yang
  /// mengerjakan paket ini. Null bila belum ada mitra di sekitar.
  Future<double?> jarakMitraTerdekat(
    LatLng lokasi,
    VehicleType kendaraan,
    String paketId,
  ) async {
    final mitra = await mitraTerdekat(lokasi, kendaraan, paketId);
    return mitra.isEmpty ? null : mitra.first.jarakKm;
  }

  /// Mitra online yang mengerjakan paket ini di sekitar [lokasi], terdekat
  /// dulu (layar 14 Pilih Mitra).
  Future<List<MitraTerdekat>> mitraTerdekat(
    LatLng lokasi,
    VehicleType kendaraan,
    String paketId,
  ) async {
    final baris = await _client.rpc(
      'nearby_partners',
      params: {
        'p_lat': lokasi.latitude,
        'p_lng': lokasi.longitude,
        'p_vehicle_type': kendaraan.name,
        'p_catalog_id': paketId,
      },
    ) as List;
    return [
      for (final b in baris)
        MitraTerdekat.fromMap(Map<String, dynamic>.from(b as Map)),
    ];
  }

  /// Alat demo: memindahkan mitra contoh ke 0,5–3 km dari posisi pengguna.
  /// Database menolaknya untuk akun bukan demo.
  Future<int> pindahkanMitraDemo(LatLng lokasi) async {
    final jumlah = await _client.rpc(
      'demo_place_near_me',
      params: {'p_lat': lokasi.latitude, 'p_lng': lokasi.longitude},
    );
    return (jumlah as num?)?.toInt() ?? 0;
  }
}
