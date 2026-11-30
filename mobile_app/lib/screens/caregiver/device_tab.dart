import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/caregiver_provider.dart';
import '../../widgets/event_visuals.dart';
import '../../widgets/link_status_chips.dart';

/// Pantalla 6 — Información del dispositivo y módulo de pruebas (latencias).
class DeviceTab extends StatelessWidget {
  const DeviceTab({super.key});

  @override
  Widget build(BuildContext context) {
    final cg = context.watch<CaregiverProvider>();
    final s = cg.status;
    final stats = cg.latencyStats();
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          mqttChip(context, cg.linkState, cg.broker.description, cg.lastError),
          networkChip(cg.network),
        ]),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Estado del teléfono de ${cg.device?.name}', style: t.titleMedium),
              const SizedBox(height: 8),
              _row('Conexión', s.online ? 'En línea' : 'Sin conexión (Last Will o sin datos)',
                  s.online ? AppTheme.ok : AppTheme.emergency),
              _row('Último reporte', s.ts == null ? '—' : '${hhmmss(s.ts!)} (${timeAgo(s.ts!)})'),
              _row('Monitoreo', s.monitoring ? 'Activado' : 'Desactivado'),
              _row('GPS', s.gps ? 'Encendido' : 'Apagado', s.gps ? null : AppTheme.warning),
              _row('Red del teléfono', s.network),
              _row('Seguimiento continuo', s.tracking ? 'Sí' : 'No'),
              _row('Tipo de nodo', s.node == 'phone' ? 'Teléfono Android' : s.node),
              if (cg.accel != null) ...[
                const Divider(),
                Text('Acelerómetro (resumen 1 s, solo en seguimiento)', style: t.titleSmall),
                _row('|a| media / máx', '${cg.accel!['mag_mean']} / ${cg.accel!['mag_max']} m/s²'),
                _row('Desviación', '${cg.accel!['mag_std']}'),
                _row('Frecuencia del sensor', '${cg.accel!['hz']} Hz'),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: cg.ping,
                icon: const Icon(Icons.network_ping),
                label: const Text('Probar comunicación (ping)'),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pruebas: tiempos medidos (Fase 8)', style: t.titleMedium),
              const SizedBox(height: 4),
              const Text(
                'Se registran automáticamente al usar "Ubicación actual", "ping" y al '
                'recibir alertas. "Retardo de evento" compara relojes de dos teléfonos: '
                'solo es válido si ambos tienen la hora automática activada.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (stats.isEmpty) const Text('Aún no hay mediciones.'),
              for (final e in stats.entries)
                _row(_kindLabel(e.key),
                    'n=${e.value.n} · media ${e.value.mean.toStringAsFixed(0)} ms · '
                    'mín ${e.value.min} · máx ${e.value.max}'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: cg.latencies.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: cg.latenciesCsv()));
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('CSV copiado: pégalo en Excel o en un correo.')));
                        },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar CSV'),
                ),
                TextButton(
                  onPressed: cg.latencies.isEmpty ? null : cg.clearLatencies,
                  child: const Text('Borrar mediciones'),
                ),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppTheme.emergency),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('¿Desvincular este dispositivo?'),
                content: const Text('Dejarás de recibir su ubicación y alertas.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desvincular')),
                ],
              ),
            );
            if (ok == true) await cg.unlink();
          },
          icon: const Icon(Icons.link_off),
          label: const Text('Desvincular dispositivo'),
        ),
      ],
    );
  }

  String _kindLabel(String k) => switch (k) {
        'cmd_rtt' => 'Ida y vuelta de comando',
        'locate_total' => 'Solicitud → ubicación',
        'event_delay' => 'Retardo de evento',
        _ => k,
      };

  Widget _row(String k, String v, [Color? color]) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 150, child: Text(k, style: const TextStyle(color: Colors.black54))),
          Expanded(
              child: Text(v, style: TextStyle(fontWeight: FontWeight.w600, color: color))),
        ]),
      );
}
