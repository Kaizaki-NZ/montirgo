import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/format.dart';

void main() {
  group('formatRupiah', () {
    test('titik ribuan tanpa spasi', () {
      expect(formatRupiah(50000), 'Rp50.000');
      expect(formatRupiah(1840000), 'Rp1.840.000');
    });
    test('nol dan negatif', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(-25000), '-Rp25.000');
    });
  });

  test('formatRentangRupiah', () {
    expect(formatRentangRupiah(45000, 108000), 'Rp45.000 – Rp108.000');
    expect(formatRentangRupiah(31000, 31000), 'Rp31.000');
  });

  test('formatJarak', () {
    expect(formatJarak(1.234), '1,2 km');
    expect(formatJarak(0.85), '850 m');
  });

  test('formatMenit', () {
    expect(formatMenit(7), '7 menit');
    expect(formatMenit(60), '1 jam');
    expect(formatMenit(75), '1 jam 15 menit');
  });

  test('formatKm', () {
    expect(formatKm(14450), '14.450 km');
  });
}
