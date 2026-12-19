import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/geo.dart';

void main() {
  test('titik yang sama berjarak 0', () {
    expect(haversineKm(-6.2, 106.8, -6.2, 106.8), 0);
  });

  test('1 derajat lintang ≈ 111,2 km', () {
    expect(haversineKm(0, 0, 1, 0), closeTo(111.19, 0.05));
  });

  test('estimasi jarak jalan = garis lurus × 1,3', () {
    final lurus = haversineKm(-6.2000, 106.8166, -6.1754, 106.8272);
    final jalan = estimasiJarakJalanKm(-6.2000, 106.8166, -6.1754, 106.8272);
    expect(jalan, closeTo(lurus * 1.3, 1e-9));
  });
}
