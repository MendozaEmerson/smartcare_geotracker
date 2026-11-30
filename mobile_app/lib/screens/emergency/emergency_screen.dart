import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/node_event.dart';
import '../../widgets/care_map.dart';
import '../../widgets/event_visuals.dart';

/// Pantalla 9 — Emergencia (teléfono del cuidador).
/// Aparece sobre cualquier pantalla al recibir SOS, caída o salida de zona,
/// con alarma sonora hasta que el cuidador pulse "Atendido".
class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({
    super.key,
    required this.event,
    required this.personName,
    required this.onAcknowledge,
  });

  final NodeEvent event;
  final String personName;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final e = event;
    return Material(
      color: AppTheme.emergency,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (e.simulated)
              Container(
                color: Colors.black26,
                padding: const EdgeInsets.all(8),
                child: const Text('PRUEBA — evento simulado, no es una emergencia real',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            const SizedBox(height: 12),
            Icon(eventIcon(e.type), size: 72, color: Colors.white),
            Text(e.type.label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
            Text('$personName · ${hhmmss(e.time)} (${timeAgo(e.time)})',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18)),
            if (e.details['geofenceName'] != null)
              Text('Zona: ${e.details['geofenceName']} (a ${e.details['distance_m']} m del centro)',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            Expanded(
              child: e.location == null
                  ? const Center(
                      child: Text('El evento llegó sin ubicación GPS.',
                          style: TextStyle(color: Colors.white, fontSize: 18)))
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: CareMap(fix: e.location),
                    ),
            ),
            if (e.location != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SelectableText(
                  '${e.location!.latitude.toStringAsFixed(6)}, ${e.location!.longitude.toStringAsFixed(6)} '
                  '(±${e.location!.accuracyM.toStringAsFixed(0)} m)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.emergency,
                minimumSize: const Size.fromHeight(64),
                textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              onPressed: onAcknowledge,
              icon: const Icon(Icons.check),
              label: const Text('Atendido: avisar que voy en camino'),
            ),
          ]),
        ),
      ),
    );
  }
}
