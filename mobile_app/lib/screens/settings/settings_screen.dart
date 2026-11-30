import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/caregiver_provider.dart';
import '../../providers/device_link_provider.dart';
import '../../providers/sensor_node_provider.dart';
import '../../providers/session_provider.dart';

/// Pantalla 10 — Configuración general.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final isNode = s.role == UserRole.monitored;
    final link = context.watch<DeviceLinkProvider>();
    final cg = context.watch<CaregiverProvider>();
    final broker = isNode ? link.broker : cg.broker;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Cuenta', style: t.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person),
            title: Text(s.displayName),
            subtitle: Text('${s.role?.label ?? ""} · '
                '${s.usesFirebase ? "cuenta Firebase" : "modo demo local (sin cuenta en la nube)"}'),
          ),
          if (isNode)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.fingerprint),
              title: const Text('Identificador del dispositivo'),
              subtitle: SelectableText(link.deviceId),
            ),
          const Divider(),
          Text('Broker MQTT', style: t.titleMedium),
          Text(broker.description),
          if (broker.isPublicTestBroker)
            const Text(
              'Broker público de prueba: sin contraseña ni cifrado. Cualquiera que '
              'conozca el tópico podría leer los datos. Úsalo solo para demostraciones.',
              style: TextStyle(color: AppTheme.warning),
            ),
          const SizedBox(height: 8),
          _BrokerForm(
            initial: broker,
            onSave: (c) => isNode ? link.saveBroker(c) : cg.saveBroker(c),
            onReset: () => isNode ? link.resetBroker() : cg.resetBroker(),
          ),
          const Divider(),
          Text('Privacidad', style: t.titleMedium),
          if (isNode) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.verified_user),
              title: const Text('Consentimiento'),
              subtitle: Text(s.consent == null
                  ? 'No otorgado'
                  : 'Otorgado ${s.consent!['grantedBy'] == 'self' ? "por la persona" : "por ${s.consent!['representativeName']}"} '
                      'el ${s.consent!['acceptedAt']}'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppTheme.emergency),
              onPressed: () async {
                final ok = await _confirm(context, '¿Retirar el consentimiento?',
                    'Se desactivará el monitoreo, se desvinculará a todos los familiares y se '
                        'borrará la última ubicación guardada en el broker.');
                if (ok && context.mounted) {
                  await context.read<DeviceLinkProvider>().revokeAll();
                  await s.revokeConsent();
                  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                }
              },
              icon: const Icon(Icons.gpp_bad),
              label: const Text('Retirar consentimiento'),
            ),
          ] else
            OutlinedButton.icon(
              onPressed: () async {
                if (await _confirm(context, '¿Borrar historial?',
                    'Se borrarán los eventos guardados en este teléfono.')) {
                  await cg.clearHistory();
                }
              },
              icon: const Icon(Icons.delete_sweep),
              label: const Text('Borrar historial de alertas'),
            ),
          const SizedBox(height: 8),
          Text(
            'Firebase: ${FirebaseEnv.isConfigured ? "configurado" : "no configurado (modo demo local)"}',
            style: const TextStyle(fontSize: 12),
          ),
          const Divider(),
          FilledButton.tonalIcon(
            onPressed: () async {
              if (!await _confirm(context, '¿Cerrar sesión?',
                  'Volverás a la pantalla de bienvenida para elegir rol.')) {
                return;
              }
              if (!context.mounted) return;
              if (isNode) {
                await context.read<SensorNodeProvider>().setMonitoring(false);
                if (context.mounted) await context.read<DeviceLinkProvider>().stop();
              } else {
                await context.read<CaregiverProvider>().stop();
              }
              await s.signOut();
              if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
            },
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión / cambiar de rol'),
          ),
          const SizedBox(height: 24),
          const Text(
            'SmartCare & GeoTracker 1.0 — Prototipo académico, UNSA, Plataformas '
            'Emergentes 2026B. No es un dispositivo médico.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  static Future<bool> _confirm(BuildContext context, String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Aceptar')),
          ],
        ),
      ) ??
      false;
}

class _BrokerForm extends StatefulWidget {
  const _BrokerForm({required this.initial, required this.onSave, required this.onReset});
  final BrokerConfig initial;
  final Future<void> Function(BrokerConfig) onSave;
  final Future<void> Function() onReset;

  @override
  State<_BrokerForm> createState() => _BrokerFormState();
}

class _BrokerFormState extends State<_BrokerForm> {
  late final _host = TextEditingController(text: widget.initial.host);
  late final _port = TextEditingController(text: '${widget.initial.port}');
  late final _user = TextEditingController(text: widget.initial.username);
  late final _pass = TextEditingController(text: widget.initial.password);
  late bool _tls = widget.initial.useTls;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_host, _port, _user, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Cambiar broker (HiveMQ Cloud, Mosquitto…)'),
      children: [
        TextField(
            controller: _host,
            decoration: const InputDecoration(
                labelText: 'Host (ej. xxxx.s1.eu.hivemq.cloud)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(
            controller: _port,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Puerto (8883 TLS / 1883 sin cifrar)', border: OutlineInputBorder())),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Usar TLS (cifrado)'),
          value: _tls,
          onChanged: (v) => setState(() {
            _tls = v;
            _port.text = v ? '8883' : '1883';
          }),
        ),
        TextField(
            controller: _user,
            decoration: const InputDecoration(labelText: 'Usuario', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(
            controller: _pass,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'Contraseña (se guarda cifrada en el teléfono)',
                border: OutlineInputBorder())),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton(
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      await widget.onSave(BrokerConfig(
                        host: _host.text.trim(),
                        port: int.tryParse(_port.text.trim()) ?? (_tls ? 8883 : 1883),
                        useTls: _tls,
                        username: _user.text.trim(),
                        password: _pass.text,
                      ));
                      if (mounted) setState(() => _busy = false);
                    },
              child: Text(_busy ? 'Conectando…' : 'Guardar y reconectar'),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _busy ? null : () => widget.onReset(),
            child: const Text('Valores por defecto'),
          ),
        ]),
        const SizedBox(height: 8),
      ],
    );
  }
}
