import 'dart:math' as math;

import '../../models/geo_fix.dart';
import '../../models/geofence.dart';

/// Distancia en metros entre dos coordenadas (fórmula de Haversine).
double haversineM(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0; // radio medio de la Tierra
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Transición detectada para una geocerca.
class GeofenceTransition {
  final Geofence geofence;
  final bool exited; // true = salió, false = volvió a entrar
  final double distanceM;
  const GeofenceTransition(this.geofence, this.exited, this.distanceM);
}

/// Evalúa geocercas en el NODO (edge): funciona aunque el cuidador tenga la
/// app cerrada.
///
/// Para evitar alertas falsas por el error del GPS se usa HISTÉRESIS:
///  - se considera "fuera" si distancia > radio + margen,
///  - se considera "dentro" si distancia < radio − margen,
///  - entre ambos valores se mantiene el estado anterior.
/// El margen crece con la incertidumbre reportada (accuracy) del fix, y los
/// fixes con precisión peor que [maxAccuracyM] se ignoran.
class GeofenceEvaluator {
  GeofenceEvaluator({this.baseMarginM = 15, this.maxAccuracyM = 80});

  final double baseMarginM;
  final double maxAccuracyM;
  final Map<String, bool> _inside = {};

  List<Geofence> _fences = const [];
  List<Geofence> get fences => _fences;

  void setGeofences(List<Geofence> fences) {
    _fences = fences;
    _inside.removeWhere((id, _) => !fences.any((f) => f.id == id));
  }

  bool? isInside(String id) => _inside[id];

  List<GeofenceTransition> evaluate(GeoFix fix) {
    final out = <GeofenceTransition>[];
    if (fix.accuracyM > maxAccuracyM) return out;
    final margin = math.max(baseMarginM, fix.accuracyM);
    for (final f in _fences.where((f) => f.active)) {
      final d = haversineM(fix.latitude, fix.longitude, f.lat, f.lng);
      final prev = _inside[f.id];
      bool? now;
      if (d > f.radiusM + margin) {
        now = false;
      } else if (d < f.radiusM - margin || (prev == null && d <= f.radiusM)) {
        now = true;
      } else {
        now = prev;
      }
      if (now == null) continue;
      if (prev != null && prev != now) {
        out.add(GeofenceTransition(f, !now, d));
      }
      // Primer fix fuera de una zona recién creada también es una salida.
      if (prev == null && now == false) out.add(GeofenceTransition(f, true, d));
      _inside[f.id] = now;
    }
    return out;
  }
}
