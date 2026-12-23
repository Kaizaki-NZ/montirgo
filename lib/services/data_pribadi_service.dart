import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/alamat_tersimpan.dart';
import '../models/kontak_darurat.dart';

/// Alamat tersimpan dan kontak darurat pelanggan. RLS hanya mengizinkan
/// pemiliknya membaca dan mengubah. Data dengan id kosong disimpan sebagai baru.
class DataPribadiService {
  DataPribadiService(this._client);

  final SupabaseClient _client;

  Future<List<AlamatTersimpan>> daftarAlamat() async => [
    for (final b in await _daftar('saved_addresses'))
      AlamatTersimpan.fromMap(b),
  ];

  Future<void> simpanAlamat(AlamatTersimpan alamat) =>
      _simpan('saved_addresses', alamat.id, alamat.keMap());

  Future<void> hapusAlamat(String id) => _hapus('saved_addresses', id);

  Future<List<KontakDarurat>> daftarKontak() async => [
    for (final b in await _daftar('emergency_contacts'))
      KontakDarurat.fromMap(b),
  ];

  Future<void> simpanKontak(KontakDarurat kontak) =>
      _simpan('emergency_contacts', kontak.id, kontak.keMap());

  Future<void> hapusKontak(String id) => _hapus('emergency_contacts', id);

  Future<List<Map<String, dynamic>>> _daftar(String tabel) =>
      _client.from(tabel).select().order('created_at', ascending: true);

  Future<void> _simpan(
    String tabel,
    String id,
    Map<String, dynamic> isi,
  ) async {
    if (id.isEmpty) {
      await _client.from(tabel).insert(isi);
    } else {
      final hasil = await _client
          .from(tabel)
          .update(isi)
          .eq('id', id)
          .select('id');
      // Tanpa ini perubahan hilang diam-diam.
      if (hasil.isEmpty) {
        throw const PostgrestException(
          message: 'Data ini sudah dihapus. Kembali lalu muat ulang daftarnya.',
        );
      }
    }
  }

  Future<void> _hapus(String tabel, String id) =>
      _client.from(tabel).delete().eq('id', id);
}
