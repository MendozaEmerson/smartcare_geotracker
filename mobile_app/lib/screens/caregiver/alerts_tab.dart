import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/node_event.dart';
import '../../providers/caregiver_provider.dart';
import '../../widgets/care_map.dart';
import '../../widgets/event_visuals.dart';

/// Pantalla 7 — Historial de alertas y eventos.
class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final cg = context.watch<CaregiverProvider>();
    final events = cg.events;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
        child: Row(children: [
          Expanded(
            child: Text('${events.length} evento(s)',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          TextButton.icon(
            onPressed: events.isEmpty ? null : () => _confirmClear(context, cg),
            icon: const Icon(Icons.delete_sweep),
            label: const Text('Borrar historial'),
          ),
        ]),
      ),
      Expanded(
        child: events.isEmpty
            ? const Center(child: Text('Sin alertas. Aquí aparecerán SOS, caídas y geocercas.'))
            : ListView.separated(
                itemCount: events.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (c, i) {
                  final e = events[i];
                  return ListTile(
                    leading: Icon(eventIcon(e.type), color: eventColor(e.type), size: 32),
                    title: Text(e.type.label + (e.simulated ? '  [PRUEBA]' : ''),
                        style: TextStyle(
                            fontWeight: e.type.isEmergency ? FontWeight.bold : FontWeight.normal)),
                    subtitle: Text([
                      '${_date(e.time)} ${hhmmss(e.time)}',
                      if (e.details['geofenceName'] != null) 'Zona: ${e.details['geofenceName']}',
                      if (e.details['peak_g'] != null) 'Pico ${e.details['peak_g']} g',
                      if (e.location == null) 'sin ubicación',
                    ].join(' · ')),
                    onTap: () => _showDetail(c, e),
                  );
                },
              ),
      ),
    ]);
  }

  String _date(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}';

  void _showDetail(BuildContext context, NodeEvent e) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.type.label, style: Theme.of(c).textTheme.titleLarge),
            if (e.simulated)
              const Text('Evento del MODO DE PRUEBA (no es una emergencia real).',
                  style: TextStyle(color: AppTheme.warning)),
            Text('Hora: ${e.time}'),
            if (e.location != null) ...[
              Text('Ubicación: ${e.location}'),
              const SizedBox(height: 8),
              SizedBox(height: 220, child: CareMap(fix: e.location)),
            ],
            if (e.details.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Detalles técnicos: ${e.details}', style: const TextStyle(fontSize: 12)),
            ],
          ]),
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, CaregiverProvider cg) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar el historial de este teléfono?'),
        content: const Text('Se eliminarán los eventos guardados en este teléfono. '
            'No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok == true) await cg.clearHistory();
  }
}
