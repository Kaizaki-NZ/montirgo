import 'dart:math';

final Random _acak = Random.secure();

/// UUID versi 4 acak, mis. "3f2b8c1e-9a4d-4f6b-8e2a-1c5d7e9f0a3b".
///
/// Dipakai untuk membuat id pesanan di aplikasi, supaya path foto kendala
/// (`{order_id}/issue-1.jpg`) sudah diketahui saat pesanan disimpan. Pesanan
/// tidak bisa di-update dari aplikasi, jadi path foto harus ikut sejak awal.
String uuidV4() {
  final b = List<int>.generate(16, (_) => _acak.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40; // versi 4
  b[8] = (b[8] & 0x3f) | 0x80; // varian RFC 4122
  final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}
