import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/geo_fix.dart';
import '../../providers/caregiver_provider.dart';
import '../../widgets/care_map.dart';
import '../../widgets/event_visuals.dart';

/// Pantalla 5 — Mapa de ubicación en tiempo real.
class MapTab extends StatefulWidget {
  const MapTab({super.key});

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  final _map = MapController();
  bool _follow = true;
  GeoFix? _lastDrawn;

  void _center(GeoFix f) {
    try {
      _map.move(toLatLng(f), _map.camera.zoom < 14 ? 16 : _map.camera.zoom);
    } catch (_) {
      // El mapa aún no se dibujó.
    }
  }

  @override
  Widget build(BuildContext context) {
    final cg = context.watch<CaregiverProvider>();
    final fix = cg.lastFix;
    if (fix != null && fix != _lastDrawn) {
      _lastDrawn = fix;
      if (_follow) WidgetsBinding.instance.addPostFrameCallback((_) => _center(fix));
    }
    return Stack(children: [
      CareMap(controller: _map, fix: fix, track: cg.track, geofences: cg.geofences),
      Positioned(
        right: 12,
        top: 12,
        child: FloatingActionButton.small(
          heroTag: 'center',
          tooltip: 'Centrar en la persona',
          onPressed: fix == null
              ? null
              : () {
                  setState(() => _follow = true);
                  _center(fix);
                },
          child: Icon(_follow ? Icons.gps_fixed : Icons.gps_not_fixed),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (fix == null)
                const Text('Aún no se recibió ninguna ubicación. Pulsa "Ubicación actual".')
              else ...[
                Text('Lat ${fix.latitude.toStringAsFixed(6)}   Lng ${fix.longitude.toStringAsFixed(6)}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text('Precisión ±${fix.accuracyM.toStringAsFixed(0)} m · medida ${timeAgo(fix.timestamp.toLocal())}'
                    '${cg.lastFixReason != null ? " · ${_reason(cg.lastFixReason!)}" : ""}'),
              ],
              if (cg.lastCmdResult != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(cg.lastCmdResult!, style: const TextStyle(color: AppTheme.brand)),
                ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: cg.waitingLocation ? null : cg.requestLocation,
                    icon: cg.waitingLocation
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                    label: const Text('Ubicación actual'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => cg.setTracking(!cg.trackingRequested),
                    icon: Icon(cg.trackingRequested ? Icons.stop_circle : Icons.route),
                    label: Text(cg.trackingRequested ? 'Detener seguimiento' : 'Seguimiento'),
                  ),
                ),
              ]),
              if (cg.trackingRequested && !cg.status.monitoring)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'El monitoreo está apagado en el otro teléfono: el seguimiento '
                    'empezará cuando la persona lo active.',
                    style: TextStyle(color: AppTheme.warning, fontSize: 12),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }

  String _reason(String r) => switch (r) {
        'periodic' => 'periódica',
        'tracking' => 'seguimiento',
        'on_demand' => 'solicitada',
        'reconnect' => 'al reconectar',
        _ => r,
      };
}
