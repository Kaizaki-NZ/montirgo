/// QR Code kecil untuk kode booking (layar 44), tanpa paket tambahan.
///
/// Hanya versi 1 (21 × 21), koreksi galat M, mode alfanumerik: cukup untuk
/// teks sampai 20 karakter A–Z, 0–9, dan tanda hubung. Pola mask selalu 0,
/// yang boleh dipakai menurut standar ISO/IEC 18004.
library;

const _ukuran = 21;
const _jumlahData = 16; // kata sandi data versi 1-M
const _jumlahKoreksi = 10;
const _alfanumerik = r'0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:';

/// Info format untuk koreksi M + mask 0 (15 bit, termasuk BCH dan XOR baku).
const _infoFormat = 0x5412;

/// Matriks QR: `hasil[baris][kolom]`, true = kotak gelap.
List<List<bool>> buatQrKecil(String teks) {
  final nilai = [for (final h in teks.split('')) _alfanumerik.indexOf(h)];
  if (teks.isEmpty || teks.length > 20 || nilai.contains(-1)) {
    throw ArgumentError.value(teks, 'teks', 'Tidak muat di QR versi 1-M');
  }
  final data = _kataData(nilai);
  return _susun([...data, ..._koreksi(data)]);
}

List<int> _kataData(List<int> nilai) {
  final bit = <int>[];
  void tambah(int angka, int panjang) {
    for (var i = panjang - 1; i >= 0; i--) {
      bit.add((angka >> i) & 1);
    }
  }

  tambah(0x2, 4); // mode alfanumerik
  tambah(nilai.length, 9);
  for (var i = 0; i + 1 < nilai.length; i += 2) {
    tambah(nilai[i] * 45 + nilai[i + 1], 11);
  }
  if (nilai.length.isOdd) tambah(nilai.last, 6);

  final sisa = _jumlahData * 8 - bit.length;
  tambah(0, sisa < 4 ? sisa : 4); // penutup
  while (bit.length % 8 != 0) {
    bit.add(0);
  }
  final kata = [
    for (var i = 0; i < bit.length; i += 8)
      bit.sublist(i, i + 8).fold(0, (a, b) => a << 1 | b),
  ];
  for (var i = 0; kata.length < _jumlahData; i++) {
    kata.add(i.isEven ? 0xEC : 0x11); // pengisi baku
  }
  return kata;
}

/// Perkalian di GF(256) dengan polinom 0x11D.
int _kali(int a, int b) {
  var hasil = 0;
  for (var i = 7; i >= 0; i--) {
    hasil = (hasil << 1) ^ ((hasil >> 7) * 0x11D);
    hasil ^= ((b >> i) & 1) * a;
  }
  return hasil;
}

/// Kata koreksi galat Reed–Solomon.
List<int> _koreksi(List<int> data) {
  final pembagi = List.filled(_jumlahKoreksi, 0)..last = 1;
  var akar = 1;
  for (var i = 0; i < _jumlahKoreksi; i++) {
    for (var j = 0; j < _jumlahKoreksi; j++) {
      pembagi[j] = _kali(pembagi[j], akar);
      if (j + 1 < _jumlahKoreksi) pembagi[j] ^= pembagi[j + 1];
    }
    akar = _kali(akar, 2);
  }
  final sisa = List.filled(_jumlahKoreksi, 0, growable: true);
  for (final d in data) {
    final faktor = d ^ sisa.removeAt(0);
    sisa.add(0);
    for (var i = 0; i < _jumlahKoreksi; i++) {
      sisa[i] ^= _kali(pembagi[i], faktor);
    }
  }
  return sisa;
}

List<List<bool>> _susun(List<int> kata) {
  final gelap = List.generate(_ukuran, (_) => List.filled(_ukuran, false));
  final terpakai = List.generate(_ukuran, (_) => List.filled(_ukuran, false));
  void pasang(int baris, int kolom, bool isi) {
    if (baris < 0 || baris >= _ukuran || kolom < 0 || kolom >= _ukuran) return;
    gelap[baris][kolom] = isi;
    terpakai[baris][kolom] = true;
  }

  // Garis waktu, lalu tiga penanda sudut beserta pemisahnya.
  for (var i = 0; i < _ukuran; i++) {
    pasang(6, i, i.isEven);
    pasang(i, 6, i.isEven);
  }
  for (final (b, k) in const [(3, 3), (3, _ukuran - 4), (_ukuran - 4, 3)]) {
    for (var db = -4; db <= 4; db++) {
      for (var dk = -4; dk <= 4; dk++) {
        final jarak = db.abs() > dk.abs() ? db.abs() : dk.abs();
        pasang(b + db, k + dk, jarak != 2 && jarak != 4);
      }
    }
  }

  // Info format, ditulis dua kali, dan satu kotak yang selalu gelap.
  bool bit(int i) => (_infoFormat >> i) & 1 == 1;
  for (var i = 0; i <= 5; i++) {
    pasang(i, 8, bit(i));
  }
  pasang(7, 8, bit(6));
  pasang(8, 8, bit(7));
  pasang(8, 7, bit(8));
  for (var i = 9; i < 15; i++) {
    pasang(8, 14 - i, bit(i));
  }
  for (var i = 0; i < 8; i++) {
    pasang(8, _ukuran - 1 - i, bit(i));
  }
  for (var i = 8; i < 15; i++) {
    pasang(_ukuran - 15 + i, 8, bit(i));
  }
  pasang(_ukuran - 8, 8, true);

  // Data berjalan zig-zag dua kolom dari kanan bawah, langsung diberi mask 0.
  var i = 0;
  for (var kanan = _ukuran - 1; kanan >= 1; kanan -= 2) {
    if (kanan == 6) kanan = 5;
    final naik = ((kanan + 1) & 2) == 0;
    for (var v = 0; v < _ukuran; v++) {
      final baris = naik ? _ukuran - 1 - v : v;
      for (final kolom in [kanan, kanan - 1]) {
        if (terpakai[baris][kolom]) continue;
        final isi =
            i < kata.length * 8 && (kata[i >> 3] >> (7 - (i & 7))) & 1 == 1;
        gelap[baris][kolom] = isi != ((baris + kolom).isEven);
        i++;
      }
    }
  }
  return gelap;
}
