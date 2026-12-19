import 'dart:math';

import 'constants.dart';

const double _jariJariBumiKm = 6371;

/// Jarak garis lurus dua titik di permukaan bumi (rumus Haversine), dalam km.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  double radian(double derajat) => derajat * pi / 180;

  final dLat = radian(lat2 - lat1);
  final dLng = radian(lng2 - lng1);
  final a = pow(sin(dLat / 2), 2) +
      cos(radian(lat1)) * cos(radian(lat2)) * pow(sin(dLng / 2), 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return _jariJariBumiKm * c;
}

/// Estimasi jarak lewat jalan = garis lurus × faktor jalan (1,3).
/// Disebut "estimasi" di UI karena bukan rute sebenarnya.
double estimasiJarakJalanKm(double lat1, double lng1, double lat2, double lng2) {
  return haversineKm(lat1, lng1, lat2, lng2) * kFaktorJalan;
}
