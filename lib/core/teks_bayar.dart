import '../models/order.dart';
import 'format.dart';

/// Kalimat tentang pembayaran, supaya bunyinya sama di semua layar.
///
/// Alurnya seperti ojek online: metode dipilih saat memesan. Digital ditahan
/// dulu sebesar estimasi (simulasi), lalu diteruskan ke mitra saat ia menekan
/// Selesaikan. Tunai diserahkan langsung ke mitra.
extension TeksBayar on Order {
  String get _mitra => derek ? 'mitra derek' : 'montir';

  bool get _digitalDitahan =>
      paymentMethod == PaymentMethod.digital && danaDitahan != null;

  /// Akibat pembatalan bagi pelanggan.
  String get kalimatBatal => _digitalDitahan
      ? 'Dana digital ${formatRupiah(danaDitahan!)} dikembalikan penuh.'
      : 'Kamu tidak dikenai biaya.';

  /// Status bayar selama pesanan berjalan, untuk pelanggan.
  String get kalimatBayarBerjalan => paymentMethod == null
      ? 'Cara bayar dipilih setelah selesai.'
      : _digitalDitahan
      ? 'Dana digital ${formatRupiah(danaDitahan!)} ditahan dulu, baru '
            'diteruskan ke $_mitra setelah selesai.'
      : 'Siapkan uang tunai untuk dibayar ke $_mitra setelah selesai.';

  /// Cara pelanggan membayar biaya cek montir bila kendaraannya diderek.
  String get kalimatBiayaCek {
    final biaya = formatRupiah(biayaCek);
    if (!_digitalDitahan) {
      return paymentMethod == PaymentMethod.cash
          ? 'Bayar biaya cek $biaya tunai ke montir.'
          : 'Biaya cek $biaya dibayar setelah montir selesai.';
    }
    final selisih = danaDitahan! - biayaCek;
    return selisih < 0
        ? 'Biaya cek $biaya: ${formatRupiah(danaDitahan!)} dari dana yang '
              'ditahan, kekurangan ${formatRupiah(-selisih)} dibayar setelah '
              'montir selesai.'
        : 'Biaya cek $biaya diambil dari dana yang ditahan'
              '${selisih == 0 ? '.' : ', sisanya ${formatRupiah(selisih)} kembali ke kamu.'}';
  }

  /// Cara mitra menerima uangnya, sebelum order selesai.
  String get kalimatBayarMitra => switch (paymentMethod) {
    PaymentMethod.digital => 'Digital: dana pelanggan sudah ditahan aplikasi.',
    PaymentMethod.cash => 'Tunai: terima uangnya dari pelanggan saat selesai.',
    null => 'Pelanggan memilih cara bayar setelah selesai.',
  };

  /// Cara mitra menerima uangnya bila order selesai dengan [harga] ini.
  String kalimatSelesaiMitra(int harga) {
    if (paymentMethod == PaymentMethod.cash) {
      return 'Terima tunai ${formatRupiah(harga)} dari pelanggan sebelum '
          'menekan Selesaikan Order.';
    }
    final ditahan = danaDitahan;
    if (paymentMethod != PaymentMethod.digital || ditahan == null) {
      return 'Pelanggan membayar setelah order selesai.';
    }
    return harga > ditahan
        ? 'Dana yang ditahan ${formatRupiah(ditahan)}. Pelanggan diminta '
              'membayar kekurangan ${formatRupiah(harga - ditahan)}.'
        : 'Dana digital masuk ke pendapatanmu begitu order selesai.';
  }

  /// Keadaan uang mitra setelah order selesai.
  String get kalimatHasilMitra {
    if (kekurangan > 0) {
      return 'Pelanggan diminta membayar kekurangan '
          '${formatRupiah(kekurangan)}. Pendapatanmu masuk setelah lunas.';
    }
    if (perluBayar) return 'Pelanggan sekarang membayar dan memberi ulasan.';
    return paymentMethod == PaymentMethod.digital
        ? 'Dana digital sudah masuk ke pendapatanmu.'
        : 'Pembayaran tunai ${formatRupiah(finalPrice ?? 0)} dari pelanggan '
              'tercatat.';
  }
}
