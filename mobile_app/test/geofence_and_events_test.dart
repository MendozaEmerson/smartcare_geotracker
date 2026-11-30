import 'package:flutter_test/flutter_test.dart';
import 'package:smartcare_geotracker/models/geo_fix.dart';
import 'package:smartcare_geotracker/models/geofence.dart';
import 'package:smartcare_geotracker/models/node_event.dart';
import 'package:smartcare_geotracker/services/geofence/geofence_evaluator.dart';

GeoFix fixAt(double lat, double lng, {double acc = 5}) =>
    GeoFix(latitude: lat, longitude: lng, accuracyM: acc, timestamp: DateTime.utc(2026));

void main() {
  // Centro: Plaza de Armas de Arequipa. 0.001° de latitud ≈ 111 m.
  const home = Geofence(id: 'casa', name: 'Casa', lat: -16.39889, lng: -71.53694, radiusM: 150);

  test('Haversine: 0.001° de latitud ≈ 111 m', () {
    expect(haversineM(-16.0, -71.0, -16.001, -71.0), closeTo(111.2, 0.5));
  });

  test('Dentro → fuera genera UNA salida; volver genera UNA entrada', () {
    final ev = GeofenceEvaluator()..setGeofences([home]);
    expect(ev.evaluate(fixAt(-16.39889, -71.53694)), isEmpty); // centro
    final out = ev.evaluate(fixAt(-16.39889 + 0.003, -71.53694)); // ~333 m
    expect(out, hasLength(1));
    expect(out.single.exited, isTrue);
    expect(ev.evaluate(fixAt(-16.39889 + 0.0031, -71.53694)), isEmpty); // sigue fuera
    final back = ev.evaluate(fixAt(-16.39889, -71.53694));
    expect(back.single.exited, isFalse);
  });

  test('Histéresis: rondar el borde no genera alertas repetidas', () {
    final ev = GeofenceEvaluator()..setGeofences([home]);
    ev.evaluate(fixAt(-16.39889, -71.53694));
    // 155 m y 145 m del centro: dentro del margen de 15 m → sin cambios.
    expect(ev.evaluate(fixAt(-16.39889 + 0.00139, -71.53694)), isEmpty);
    expect(ev.evaluate(fixAt(-16.39889 + 0.00130, -71.53694)), isEmpty);
  });

  test('Fixes muy imprecisos se ignoran', () {
    final ev = GeofenceEvaluator()..setGeofences([home]);
    ev.evaluate(fixAt(-16.39889, -71.53694));
    expect(ev.evaluate(fixAt(-16.39889 + 0.01, -71.53694, acc: 500)), isEmpty);
  });

  test('Geocerca inactiva no se evalúa', () {
    final ev = GeofenceEvaluator()..setGeofences([home.copyWith(active: false)]);
    expect(ev.evaluate(fixAt(-16.39889 + 0.01, -71.53694)), isEmpty);
  });

  test('NodeEvent: JSON ida y vuelta conserva id, tipo y ubicación', () {
    final e = NodeEvent(
      type: NodeEventType.geofenceExit,
      time: DateTime.utc(2026, 11, 29, 10),
      location: fixAt(-16.4, -71.5),
      details: const {'geofenceName': 'Casa'},
    );
    final back = NodeEvent.tryParse(e.toJson())!;
    expect(back.eventId, e.eventId);
    expect(back.type, NodeEventType.geofenceExit);
    expect(back.location!.latitude, -16.4);
    expect(back.details['geofenceName'], 'Casa');
    expect(NodeEvent.tryParse({'type': 'desconocido', 'ts': 1}), isNull);
  });

  test('Solo SOS, caída y salida de zona son emergencias', () {
    expect(NodeEventType.values.where((t) => t.isEmergency).toSet(),
        {NodeEventType.sos, NodeEventType.fallAlert, NodeEventType.geofenceExit});
    expect(NodeEventType.candidateRejected.isTransmitted, isFalse);
  });
}
