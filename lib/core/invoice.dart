import '../models/order.dart';

/// Isi Invoice (layar 18), dihitung dari kolom pesanan yang tersimpan. Jasa dan
/// suku cadang tidak dicatat terpisah, jadi selisih dari estimasi ditulis
/// sebagai penyesuaian; jumlah barisnya selalu sama dengan total.
extension InvoiceOrder on Order {
  bool get punyaInvoice =>
      status == OrderStatus.completed && sudahDibayar && finalPrice != null;

  DateTime get _tanggalInvoice => (completedAt ?? createdAt).toLocal();

  /// Dari id pesanan, jadi selalu sama setiap kali dibuka.
  String get nomorInvoice {
    final kode = id.replaceAll('-', '').toUpperCase();
    final pendek = kode.length > 8 ? kode.substring(0, 8) : kode;
    return 'INV/MG/${_tanggalInvoice.year}/$pendek';
  }

  List<(String, int)> get rincianInvoice {
    final akhir = finalPrice ?? 0;
    if (derekDisetujui) return [('Biaya cek montir', akhir)];
    final awal = estimatedPrice;
    if (awal == null || awal == akhir) return [(judul, akhir)];
    return [('$judul (estimasi)', awal), ('Penyesuaian harga', akhir - awal)];
  }

  bool get adaPenyesuaian => rincianInvoice.length > 1;

  /// Dana digital yang ditambahkan pelanggan setelah pekerjaan selesai.
  int get kekuranganTerbayar {
    final ditahan = danaDitahan, akhir = finalPrice;
    final kurang = sudahDibayar && ditahan != null && akhir != null;
    return kurang && akhir > ditahan ? akhir - ditahan : 0;
  }
}
