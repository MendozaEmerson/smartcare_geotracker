import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/device_link_provider.dart';
import '../../providers/sensor_node_provider.dart';
import '../../providers/session_provider.dart';
import '../../services/sensors/location_service.dart';
import '../../widgets/link_status_chips.dart';
import '../../widgets/sos_button.dart';
import '../../widgets/status_chip.dart';
import '../sensor_lab/sensor_lab_screen.dart';
import '../settings/settings_screen.dart';

/// Pantalla 4 (rol persona monitoreada) — Panel principal, simple y grande.
class MonitoredHomeScreen extends StatefulWidget {
  const MonitoredHomeScreen({super.key});

  @override
  State<MonitoredHomeScreen> createState() => _MonitoredHomeScreenState();
}

class _MonitoredHomeScreenState extends State<MonitoredHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<SensorNodeProvider>().init();
      if (mounted) await context.read<DeviceLinkProvider>().start();
    });
  }

  @override
  Widget build(BuildContext context) {
    final node = context.watch<SensorNodeProvider>();
    final link = context.watch<DeviceLinkProvider>();
    final session = context.watch<SessionProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text('Hola, ${session.displayName}'),
        actions: [
          IconButton(
            tooltip: 'Diagnóstico del nodo',
            icon: const Icon(Icons.sensors),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SensorLabScreen())),
          ),
          IconButton(
            tooltip: 'Configuración',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 220),
        children: [
          if (link.notice != null)
            Card(
              color: Colors.green.shade50,
              child: ListTile(
                leading: const Icon(Icons.volunteer_activism, color: AppTheme.ok),
                title: Text(link.notice!, style: const TextStyle(fontSize: 18)),
                trailing: IconButton(icon: const Icon(Icons.close), onPressed: link.clearNotice),
              ),
            ),
          if (link.pendingRequest != null) _PairRequestCard(link: link),
          Wrap(spacing: 8, runSpacing: 8, children: [
            mqttChip(context, link.linkState, link.broker.description, link.lastError),
            networkChip(link.network),
            StatusChip(
              icon: node.gpsServiceOn ? Icons.gps_fixed : Icons.gps_off,
              label: node.gpsServiceOn ? 'GPS encendido' : 'GPS apagado',
              color: node.gpsServiceOn ? AppTheme.ok : AppTheme.emergency,
              onTap: node.gpsServiceOn ? null : node.openLocationSettings,
            ),
            if (link.pendingEvents > 0)
              StatusChip(
                icon: Icons.schedule_send,
                label: '${link.pendingEvents} aviso(s) en cola',
                color: AppTheme.warning,
              ),
          ]),
          if (link.broker.isPublicTestBroker)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                '⚠ Usando el broker PÚBLICO de prueba (sin cifrar). Configura tu '
                'broker privado en Configuración antes de usar datos reales.',
                style: TextStyle(color: AppTheme.warning, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            color: node.monitoring ? Colors.green.shade50 : null,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              title: Text(node.monitoring ? 'Monitoreo ACTIVADO' : 'Monitoreo desactivado',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              subtitle: Text(node.monitoring
                  ? 'Se vigilan posibles caídas y se comparte tu ubicación.'
                  : 'Actívalo para vigilar caídas y compartir tu ubicación.'),
              value: node.monitoring,
              onChanged: (v) => node.setMonitoring(v),
            ),
          ),
          if (node.locationAccess != null && node.locationAccess != LocationAccess.granted)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: node.locationAccess == LocationAccess.denied
                    ? node.requestLocationPermission
                    : node.openLocationSettings,
                icon: const Icon(Icons.location_disabled),
                label: Text(node.locationAccess!.label),
              ),
            ),
          if (node.tracking)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Tu familiar activó el seguimiento continuo.',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 16),
          Text('Mis familiares', style: Theme.of(context).textTheme.titleLarge),
          if (link.caregivers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Aún no hay familiares vinculados. Nadie recibe tus avisos.',
                  style: TextStyle(color: AppTheme.emergency)),
            ),
          for (final e in link.caregivers.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person),
              title: Text(e.value),
              trailing: IconButton(
                tooltip: 'Desvincular',
                icon: const Icon(Icons.link_off),
                onPressed: () => _confirmUnlink(context, link, e.key, e.value),
              ),
            ),
          const SizedBox(height: 8),
          _PairingCard(link: link),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SosButton(
        size: 170,
        onActivated: () async {
          final messenger = ScaffoldMessenger.of(context);
          final e = await node.triggerSos();
          messenger.showSnackBar(SnackBar(
            backgroundColor: AppTheme.emergency,
            duration: const Duration(seconds: 6),
            content: Text(link.caregivers.isEmpty
                ? 'SOS registrado, pero no tienes familiares vinculados.'
                : 'SOS enviado a tus familiares'
                    '${e.location == null ? " (sin ubicación)" : " con tu ubicación"}.'),
          ));
        },
      ),
    );
  }

  Future<void> _confirmUnlink(
      BuildContext context, DeviceLinkProvider link, String id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Desvincular a $name?'),
        content: const Text('Dejará de ver tu ubicación y de recibir tus alertas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desvincular')),
        ],
      ),
    );
    if (ok == true) await link.removeCaregiver(id);
  }
}

class _PairRequestCard extends StatelessWidget {
  const _PairRequestCard({required this.link});
  final DeviceLinkProvider link;

  @override
  Widget build(BuildContext context) {
    final r = link.pendingRequest!;
    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${r.caregiverName} quiere acompañarte',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Si aceptas, podrá ver tu ubicación y recibirá tus alertas de '
              'caída y SOS.'),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                  onPressed: () => link.respondPairing(false), child: const Text('Rechazar')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                  onPressed: () => link.respondPairing(true), child: const Text('Aceptar')),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _PairingCard extends StatefulWidget {
  const _PairingCard({required this.link});
  final DeviceLinkProvider link;

  @override
  State<_PairingCard> createState() => _PairingCardState();
}

class _PairingCardState extends State<_PairingCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.link.pairingCode != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final code = link.pairingCode;
    if (code == null) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: link.linkState.name == 'connected' ? link.startPairing : null,
        icon: const Icon(Icons.person_add),
        label: Text(link.linkState.name == 'connected'
            ? 'Vincular a un familiar'
            : 'Vincular (requiere conexión)'),
      );
    }
    final left = link.pairingExpires!.difference(DateTime.now());
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          const Text('Dicta este código a tu familiar:'),
          const SizedBox(height: 8),
          SelectableText(
            '${code.substring(0, 3)} ${code.substring(3)}',
            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 4),
          ),
          Text('Válido ${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')} min'),
          TextButton(onPressed: link.stopPairing, child: const Text('Cancelar')),
        ]),
      ),
    );
  }
}
