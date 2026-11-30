import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/theme/app_theme.dart';
import '../models/geo_fix.dart';
import '../models/geofence.dart';

/// Centro por defecto: Plaza de Armas de Arequipa (solo si aún no hay datos).
const LatLng kDefaultCenter = LatLng(-16.39889, -71.53694);

LatLng toLatLng(GeoFix f) => LatLng(f.latitude, f.longitude);

/// Mapa interactivo con OpenStreetMap (sin clave ni tarjeta de crédito).
///
/// Dibuja: última posición, círculo de precisión GPS, recorrido reciente y
/// geocercas. Cumple la política de uso de OSM: User-Agent propio y
/// atribución visible.
class CareMap extends StatelessWidget {
  const CareMap({
    super.key,
    this.controller,
    this.fix,
    this.track = const [],
    this.geofences = const [],
    this.onLongPress,
    this.draftCenter,
    this.draftRadiusM,
  });

  final MapController? controller;
  final GeoFix? fix;
  final List<GeoFix> track;
  final List<Geofence> geofences;
  final void Function(LatLng point)? onLongPress;

  /// Geocerca en edición (editor de zonas).
  final LatLng? draftCenter;
  final double? draftRadiusM;

  @override
  Widget build(BuildContext context) {
    final center = draftCenter ?? (fix != null ? toLatLng(fix!) : kDefaultCenter);
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: fix != null || draftCenter != null ? 16 : 13,
        onLongPress: onLongPress == null ? null : (_, p) => onLongPress!(p),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'pe.edu.unsa.smartcare_geotracker',
        ),
        CircleLayer(circles: [
          for (final g in geofences.where((g) => g.active))
            CircleMarker(
              point: LatLng(g.lat, g.lng),
              radius: g.radiusM,
              useRadiusInMeter: true,
              color: Colors.green.withValues(alpha: 0.12),
              borderColor: Colors.green.shade700,
              borderStrokeWidth: 2,
            ),
          if (draftCenter != null && draftRadiusM != null)
            CircleMarker(
              point: draftCenter!,
              radius: draftRadiusM!,
              useRadiusInMeter: true,
              color: Colors.blue.withValues(alpha: 0.15),
              borderColor: Colors.blue.shade700,
              borderStrokeWidth: 2,
            ),
          if (fix != null && fix!.accuracyM > 0)
            CircleMarker(
              point: toLatLng(fix!),
              radius: fix!.accuracyM,
              useRadiusInMeter: true,
              color: AppTheme.brand.withValues(alpha: 0.15),
              borderColor: AppTheme.brand,
              borderStrokeWidth: 1,
            ),
        ]),
        if (track.length > 1)
          PolylineLayer(polylines: [
            Polyline(
              points: track.map(toLatLng).toList(),
              strokeWidth: 3,
              color: AppTheme.brand.withValues(alpha: 0.7),
            ),
          ]),
        MarkerLayer(markers: [
          if (fix != null)
            Marker(
              point: toLatLng(fix!),
              width: 48,
              height: 48,
              child: const Icon(Icons.person_pin_circle, size: 48, color: AppTheme.emergency),
            ),
          if (draftCenter != null)
            Marker(
              point: draftCenter!,
              width: 36,
              height: 36,
              child: const Icon(Icons.location_on, size: 36, color: Colors.blue),
            ),
        ]),
        const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
      ],
    );
  }
}
