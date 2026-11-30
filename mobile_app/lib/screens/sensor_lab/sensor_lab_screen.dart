import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/node_event.dart';
import '../../providers/sensor_node_provider.dart';
import '../../services/fall_detection/fall_detection_config.dart';
import '../../services/fall_detection/fall_detector.dart';
import '../../services/fall_detection/fall_simulator.dart';
import '../../services/sensors/location_service.dart';
import '../../widgets/accel_chart.dart';
import '../../widgets/sos_button.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/event_visuals.dart';

/// LABORATORIO DEL NODO SENSOR (Fase 4).
///
/// Muestra en vivo lo que mide el teléfono (GPS + acelerómetro), el estado
/// del detector de caídas, el modo de prueba y la grabación CSV.
/// En la Fase 6 esta pantalla quedará como "Diagnóstico del nodo" dentro de la
/// app de la persona monitoreada.
class SensorLabScreen extends StatefulWidget {
  const SensorLabScreen({super.key});

  @override
  State<SensorLabScreen> createState() => _SensorLabScreenState();
}

class _SensorLabScreenState extends State<SensorLabScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<SensorNodeProvider>().init());
  }

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    return Scaffold(
        appBar: AppBar(
          title: const Text('Diagnóstico del nodo'),
          actions: [
            Row(children: [
              Text(node.monitoring ? 'Monitoreo ON' : 'Monitoreo OFF'),
              Switch(
                value: node.monitoring,
                onChanged: (v) => node.setMonitoring(v),
              ),
            ]),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 200),
          children: const [
            _StatusBar(),
            _LocationCard(),
            _AccelCard(),
            _DetectorCard(),
            _SimulationCard(),
            _RecorderCard(),
            _EventLogCard(),
          ],
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: SosButton(onActivated: () async {
          final messenger = ScaffoldMessenger.of(context);
          final e = await node.triggerSos();
          messenger.showSnackBar(SnackBar(
            backgroundColor: AppTheme.emergency,
            content: Text(
                'SOS generado ${e.location != null ? "con ubicación ${e.location}" : "SIN ubicación"}. '
                '${node.sinkIsRemote ? "Enviado por MQTT." : "Solo local (sin conexión)."}'),
          ));
        }),
      );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar();

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final access = node.locationAccess;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        StatusChip(
          icon: node.gpsServiceOn ? Icons.gps_fixed : Icons.gps_off,
          label: node.gpsServiceOn ? 'GPS encendido' : 'GPS apagado',
          color: node.gpsServiceOn ? AppTheme.ok : AppTheme.emergency,
          onTap: node.gpsServiceOn ? null : node.openLocationSettings,
        ),
        StatusChip(
          icon: access == LocationAccess.granted ? Icons.verified_user : Icons.lock,
          label: access?.label ?? 'Permiso sin consultar',
          color: access == LocationAccess.granted ? AppTheme.ok : AppTheme.warning,
          onTap: access == LocationAccess.granted
              ? null
              : (access == LocationAccess.deniedForever ||
                      access == LocationAccess.serviceDisabled)
                  ? node.openLocationSettings
                  : node.requestLocationPermission,
        ),
        StatusChip(
          icon: Icons.speed,
          label: '${node.measuredHz.toStringAsFixed(0)} Hz',
          color: node.measuredHz > 25 ? AppTheme.ok : AppTheme.warning,
        ),
        StatusChip(
          icon: node.sinkIsRemote ? Icons.cloud_done : Icons.cloud_off,
          label: node.sinkIsRemote ? 'Transmitiendo' : 'Solo local',
          color: node.sinkIsRemote ? AppTheme.ok : Colors.grey,
          onTap: () => ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(node.sinkDescription))),
        ),
      ]),
    );
  }
}

class _LocationCard extends StatefulWidget {
  const _LocationCard();
  @override
  State<_LocationCard> createState() => _LocationCardState();
}

class _LocationCardState extends State<_LocationCard> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final fix = node.lastFix;
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.location_on),
            const SizedBox(width: 8),
            Text('Ubicación GPS', style: t.titleMedium),
          ]),
          const SizedBox(height: 8),
          if (fix == null)
            const Text('Sin ubicación todavía. Activa el monitoreo o pulsa el botón.')
          else ...[
            _kv('Latitud', fix.latitude.toStringAsFixed(6)),
            _kv('Longitud', fix.longitude.toStringAsFixed(6)),
            _kv('Precisión', '± ${fix.accuracyM.toStringAsFixed(1)} m'),
            _kv('Altitud', '${fix.altitudeM?.toStringAsFixed(0) ?? "-"} m'),
            _kv('Velocidad', '${((fix.speedMps ?? 0) * 3.6).toStringAsFixed(1)} km/h'),
            _kv('Hora del fix', TimeOfDay.fromDateTime(fix.timestamp.toLocal()).format(context)),
            if (fix.isMocked)
              const Text('⚠ Ubicación simulada por otra app',
                  style: TextStyle(color: AppTheme.warning)),
          ],
          if (node.locationError != null)
            Text(node.locationError!, style: const TextStyle(color: AppTheme.emergency)),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _loading
                ? null
                : () async {
                    setState(() => _loading = true);
                    await node.refreshLocation();
                    if (mounted) setState(() => _loading = false);
                  },
            icon: _loading
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
            label: const Text('Obtener ubicación ahora'),
          ),
        ]),
      ),
    );
  }
}

class _AccelCard extends StatelessWidget {
  const _AccelCard();

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final s = node.latest;
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.vibration),
            const SizedBox(width: 8),
            Text('Acelerómetro (m/s², incluye gravedad)', style: t.titleMedium),
          ]),
          const SizedBox(height: 8),
          if (s == null)
            const Text('Activa el monitoreo o ejecuta una simulación para ver datos.')
          else
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _axis('X', s.x, Colors.red),
              _axis('Y', s.y, Colors.green),
              _axis('Z', s.z, Colors.blue),
              _axis('|a|', s.magnitude, Colors.black, sub: '${s.magnitudeG.toStringAsFixed(2)} g'),
            ]),
          const SizedBox(height: 12),
          AccelChart(
            magnitudes: node.magHistory,
            freeFallG: node.config.freeFallThresholdG,
            impactG: node.config.impactThresholdG,
          ),
        ]),
      ),
    );
  }

  Widget _axis(String name, double v, Color c, {String? sub}) => Column(children: [
        Text(name, style: TextStyle(color: c, fontWeight: FontWeight.bold)),
        Text(v.toStringAsFixed(2), style: const TextStyle(fontSize: 18, fontFeatures: [])),
        if (sub != null) Text(sub, style: const TextStyle(fontSize: 12)),
      ]);
}

class _DetectorCard extends StatelessWidget {
  const _DetectorCard();

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final a = node.lastAnalysis;
    final c = node.config;
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.psychology),
            const SizedBox(width: 8),
            Text('Detector de posibles caídas', style: t.titleMedium),
          ]),
          const SizedBox(height: 8),
          _kv('Estado', node.detectorState.label),
          _kv('Umbral caída libre', '< ${c.freeFallThresholdG.toStringAsFixed(2)} g durante ${c.minFreeFallMs} ms'),
          _kv('Umbral impacto', '> ${c.impactThresholdG.toStringAsFixed(2)} g'),
          _kv('Quietud', 'std < ${c.stillnessMaxStd.toStringAsFixed(2)} m/s² en ${c.stillnessWindowMs} ms (busca hasta ${c.maxStillnessWaitMs} ms)'),
          _kv('Cambio de postura', '≥ ${c.minOrientationChangeDeg.toStringAsFixed(0)}°'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Exigir caída libre antes del impacto'),
            value: c.requireFreeFall,
            onChanged: (v) => node.updateConfig(c.copyWith(requireFreeFall: v)),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Calibración de umbrales (pruebas)'),
            subtitle: const Text('Cambia los valores y repite la prueba; anota resultados.'),
            children: [
              _slider('Umbral de impacto', c.impactThresholdG, 1.5, 6, 'g',
                  (v) => node.updateConfig(c.copyWith(impactThresholdG: v))),
              _slider('Umbral de caída libre', c.freeFallThresholdG, 0.2, 0.9, 'g',
                  (v) => node.updateConfig(c.copyWith(freeFallThresholdG: v))),
              _slider('Quietud: std máxima', c.stillnessMaxStd, 0.4, 3, 'm/s²',
                  (v) => node.updateConfig(c.copyWith(stillnessMaxStd: v))),
              _slider('Cambio de postura mínimo', c.minOrientationChangeDeg, 15, 80, '°',
                  (v) => node.updateConfig(c.copyWith(minOrientationChangeDeg: v))),
              TextButton(
                onPressed: () => node.updateConfig(const FallDetectionConfig()),
                child: const Text('Restaurar valores por defecto'),
              ),
            ],
          ),
          const Divider(),
          Text('Último análisis', style: t.titleSmall),
          if (a == null)
            const Text('Aún no hubo impactos candidatos.')
          else ...[
            _kv('Resultado', a.isFall ? 'POSIBLE CAÍDA' : 'Descartado'),
            _kv('Pico', '${a.peakG.toStringAsFixed(2)} g'),
            _kv('Caída libre', '${a.freeFallMs} ms'),
            _kv('Cambio de orientación', '${a.orientationChangeDeg.toStringAsFixed(0)}°'),
            _kv('Movimiento post-impacto', 'std ${a.postImpactStd.toStringAsFixed(2)} m/s²'),
            if (a.rejectionReason != null) Text('Motivo: ${a.rejectionReason}'),
          ],
          const SizedBox(height: 8),
          const Text(
            'Aviso: algoritmo experimental de umbrales con fines académicos. '
            'NO es un dispositivo médico validado.',
            style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ]),
      ),
    );
  }
}

class _SimulationCard extends StatelessWidget {
  const _SimulationCard();

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final t = Theme.of(context).textTheme;
    return Card(
      color: Colors.amber.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.science),
            const SizedBox(width: 8),
            Text('Modo de prueba (SIMULACIÓN)', style: t.titleMedium),
          ]),
          const SizedBox(height: 4),
          const Text(
              'Reproduce señales sintéticas a 50 Hz a través del MISMO detector. '
              'Mientras dura, se ignoran los datos reales. Los eventos quedan marcados como simulados.'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final sc in SimScenario.values)
              (node.runningScenario == sc)
                  ? FilledButton.icon(
                      onPressed: node.stopScenario,
                      icon: const Icon(Icons.stop),
                      label: Text('Detener: ${sc.label}'),
                    )
                  : OutlinedButton(
                      onPressed: () => node.runScenario(sc),
                      child: Text('${sc.label} ${sc.expectedFall ? "⚠" : ""}'),
                    ),
          ]),
          const SizedBox(height: 4),
          const Text('⚠ = el detector debería marcar posible caída.',
              style: TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }
}

class _RecorderCard extends StatefulWidget {
  const _RecorderCard();
  @override
  State<_RecorderCard> createState() => _RecorderCardState();
}

class _RecorderCardState extends State<_RecorderCard> {
  final _label = TextEditingController(text: 'caminar');
  String? _lastPath;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final rec = node.recorder;
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.fiber_manual_record, color: Colors.red),
            const SizedBox(width: 8),
            Text('Grabación de datos (CSV)', style: t.titleMedium),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _label,
            enabled: !rec.isRecording,
            decoration: const InputDecoration(
              labelText: 'Etiqueta de la actividad (ej.: caminar, sentarse, caida_colchon)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.icon(
              onPressed: () async {
                if (rec.isRecording) {
                  final path = await node.stopRecording();
                  setState(() => _lastPath = path);
                } else {
                  if (!node.monitoring && node.runningScenario == null) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Activa el monitoreo para grabar datos reales')));
                    return;
                  }
                  node.startRecording(_label.text.trim());
                }
              },
              icon: Icon(rec.isRecording ? Icons.stop : Icons.play_arrow),
              label: Text(rec.isRecording ? 'Detener y guardar' : 'Iniciar grabación'),
            ),
            const SizedBox(width: 12),
            if (rec.isRecording) Text('${rec.count} muestras'),
          ]),
          if (_lastPath != null) ...[
            const SizedBox(height: 8),
            SelectableText('Guardado en: $_lastPath', style: const TextStyle(fontSize: 12)),
          ],
        ]),
      ),
    );
  }
}

class _EventLogCard extends StatelessWidget {
  const _EventLogCard();

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.history),
            const SizedBox(width: 8),
            Expanded(child: Text('Eventos del nodo', style: t.titleMedium)),
            TextButton(onPressed: node.clearEvents, child: const Text('Limpiar')),
          ]),
          if (node.events.isEmpty) const Text('Sin eventos.'),
          for (final e in node.events.take(30))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(eventIcon(e.type),
                  color: e.type.isEmergency ? AppTheme.emergency : null),
              title: Text('${e.type.label}${e.simulated ? "  [SIMULADO]" : ""}'),
              subtitle: Text([
                TimeOfDay.fromDateTime(e.time).format(context),
                if (e.location != null) e.location.toString(),
                if (e.details['reason'] != null) e.details['reason'],
                if (e.details['peak_g'] != null) 'pico ${e.details['peak_g']} g',
              ].join(' · ')),
            ),
        ]),
      ),
    );
  }


}

Widget _slider(String label, double value, double min, double max, String unit,
        ValueChanged<double> onChanged) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$label: ${value.toStringAsFixed(unit == '°' ? 0 : 2)} $unit'),
      Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: ((max - min) * (unit == '°' ? 1 : 20)).round(),
        onChanged: onChanged,
      ),
    ]);

Widget _kv(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 170, child: Text(k, style: const TextStyle(color: Colors.black54))),
        Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );
