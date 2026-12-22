import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/estimasi.dart';
import '../models/service_package.dart';
import '../models/vehicle.dart';

/// Membaca katalog layanan & tarif (tabel service_catalog, hanya-baca).
class CatalogService {
  CatalogService(this._client);

  final SupabaseClient _client;

  /// Paket aktif untuk satu jenis layanan & kendaraan, termurah dulu.
  Future<List<ServicePackage>> paket(
    ServiceType layanan,
    VehicleType kendaraan,
  ) async {
    final baris = await _client
        .from('service_catalog')
        .select()
        .eq('service_type', layanan.name)
        .eq('vehicle_type', kendaraan.name)
        .eq('is_active', true)
        .order('base_price', ascending: true); // bawaan supabase-dart: menurun
    return baris.map(ServicePackage.fromMap).toList();
  }

  /// Semua paket aktif, termurah dulu (layar 41 Layanan & Tarif).
  Future<List<ServicePackage>> semuaPaket() async {
    final baris = await _client
        .from('service_catalog')
        .select()
        .eq('is_active', true)
        .order('base_price', ascending: true);
    return baris.map(ServicePackage.fromMap).toList();
  }
}

extension EstimasiKatalog on CatalogService {
  /// Estimasi biaya derek antara dua titik dengan tarif di katalog.
  Future<EstimasiDerek> estimasiDerek(
    VehicleType kendaraan,
    LatLng dari,
    LatLng ke,
  ) async {
    final tarif = (await paket(ServiceType.towing, kendaraan)).first;
    return EstimasiDerek.antara(
      dari,
      ke,
      tarifDasar: tarif.basePrice,
      tarifPerKm: tarif.pricePerKm,
    );
  }
}
