import 'package:flutter_test/flutter_test.dart';
import 'package:smartcare_geotracker/models/accel_sample.dart';
import 'package:smartcare_geotracker/models/geo_fix.dart';
import 'package:smartcare_geotracker/models/node_event.dart';
import 'package:smartcare_geotracker/utils/vector_math.dart';

void main() {
  test('Magnitud de un teléfono en reposo ≈ 1 g', () {
    const s = AccelSample(0, 0, 9.80665, 0);
    expect(s.magnitudeG, closeTo(1.0, 1e-9));
  });

  test('Magnitud independiente de la orientación', () {
    const a = AccelSample(0, 3, 4, 0); // 5 m/s²
    const b = AccelSample(0, 0, 0, 5);
    expect(a.magnitude, closeTo(b.magnitude, 1e-9));
  });

  test('Ángulo entre "de pie" y "acostado" = 90°', () {
    expect(const Vec3(0, 9.8, 0).angleToDeg(const Vec3(0, 0, 9.8)),
        closeTo(90, 1e-6));
  });

  test('Desviación estándar', () {
    expect(stdDev([2, 4, 4, 4, 5, 5, 7, 9]), closeTo(2.0, 1e-9));
    expect(stdDev([5]), 0);
  });

  test('GeoFix JSON ida y vuelta', () {
    final f = GeoFix(
      latitude: -16.4040,
      longitude: -71.5240,
      accuracyM: 6.5,
      timestamp: DateTime.utc(2026, 11, 23, 15),
    );
    final back = GeoFix.fromJson(f.toJson());
    expect(back.latitude, f.latitude);
    expect(back.longitude, f.longitude);
    expect(back.accuracyM, 6.5);
    expect(back.timestamp, f.timestamp);
  });

  test('NodeEvent serializa tipo, bandera de simulación y ubicación', () {
    final e = NodeEvent(
      type: NodeEventType.sos,
      time: DateTime.utc(2026, 11, 23),
      simulated: true,
      location: GeoFix(
          latitude: 1, longitude: 2, accuracyM: 3, timestamp: DateTime.utc(2026)),
    );
    final j = e.toJson();
    expect(j['type'], 'sos');
    expect(j['simulated'], true);
    expect((j['location'] as Map)['lat'], 1);
  });
}
