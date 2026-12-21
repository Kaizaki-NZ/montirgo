import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/uuid.dart';
import '../models/order.dart';
import '../models/permintaan_darurat.dart';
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

  /// Kolom pesanan + nama paket, jenis kendaraan paket, dan nama kendaraan.
  static const _kolom =
      '*, service_catalog(name, vehicle_type), vehicles(brand, model)';

  /// Membuat pesanan Darurat berstatus `searching`. Trigger database mengisi
  /// status dan batas waktu pencarian (3 menit), jadi nilai dari aplikasi
  /// untuk kolom itu diabaikan.
  Future<HasilPesan> buatDarurat(
    PermintaanDarurat p, {
    required String customerId,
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
    }, p.foto);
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
      'issue_category': lama.issueCategory,
      'issue_description': lama.issueDescription,
      'distance_km': lama.distanceKm,
      'estimated_price': lama.estimatedPrice,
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
  Stream<Order> pantau(String orderId) {
    return _client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', orderId)
        .where((baris) => baris.isNotEmpty)
        .map((baris) => Order.fromMap(baris.first));
  }

  Future<Order> ambil(String orderId) async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .eq('id', orderId)
        .single();
    return Order.fromMap(baris);
  }

  /// Pesanan pelanggan yang masih berjalan (terbaru), untuk kartu Pesanan Aktif.
  Future<Order?> aktifTerbaru() async {
    final baris = await _client
        .from('orders')
        .select(_kolom)
        .inFilter('status', _statusAktif)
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
    final baris = await _client.rpc(
      'nearby_partners',
      params: {
        'p_lat': lokasi.latitude,
        'p_lng': lokasi.longitude,
        'p_vehicle_type': kendaraan.name,
        'p_catalog_id': paketId,
      },
    ) as List;
    if (baris.isEmpty) return null;
    final jarak = (baris.first as Map)['distance_km'];
    return jarak is num ? jarak.toDouble() : double.tryParse('$jarak');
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
