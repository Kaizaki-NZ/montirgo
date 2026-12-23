import 'package:latlong2/latlong.dart';

/// Satu alamat tersimpan pelanggan (tabel saved_addresses).
class AlamatTersimpan {
  const AlamatTersimpan({
    required this.id,
    required this.label,
    required this.titik,
    this.alamat,
  });

  final String id;

  /// Nama yang diberi pelanggan, mis. "Rumah".
  final String label;
  final LatLng titik;
  final String? alamat;

  factory AlamatTersimpan.fromMap(Map<String, dynamic> map) => AlamatTersimpan(
    id: map['id'] as String,
    label: map['label'] as String,
    titik: LatLng(
      (map['lat'] as num).toDouble(),
      (map['lng'] as num).toDouble(),
    ),
    alamat: map['address'] as String?,
  );

  Map<String, dynamic> keMap() => {
    'label': label,
    'address': alamat,
    'lat': titik.latitude,
    'lng': titik.longitude,
  };
}
