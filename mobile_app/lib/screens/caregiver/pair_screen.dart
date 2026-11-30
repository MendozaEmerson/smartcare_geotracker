import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/caregiver_provider.dart';
import '../../widgets/link_status_chips.dart';
import '../settings/settings_screen.dart';

/// Vincular el teléfono del cuidador con el de la persona monitoreada.
class PairScreen extends StatefulWidget {
  const PairScreen({super.key});

  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _pair() async {
    final code = _code.text.replaceAll(' ', '');
    if (code.length != 6) {
      setState(() => _error = 'El código tiene 6 dígitos.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<CaregiverProvider>().pair(code);
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cg = context.watch<CaregiverProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vincular dispositivo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(spacing: 8, children: [
            mqttChip(context, cg.linkState, cg.broker.description, cg.lastError),
            networkChip(cg.network),
          ]),
          const SizedBox(height: 16),
          const Text(
            '1. En el teléfono de la persona, pulsa "Vincular a un familiar".\n'
            '2. Escribe aquí el código de 6 dígitos que aparece.\n'
            '3. La persona debe pulsar "Aceptar" en su teléfono.\n\n'
            'Ambos teléfonos deben usar el MISMO broker (Configuración).',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 7,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]'))],
            style: const TextStyle(fontSize: 32, letterSpacing: 6),
            textAlign: TextAlign.center,
            decoration: const InputDecoration(
                labelText: 'Código', border: OutlineInputBorder(), counterText: ''),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: AppTheme.emergency)),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: _busy || !(cg.linkState.name == 'connected') ? null : _pair,
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.link),
            label: Text(_busy ? 'Esperando que la persona acepte…' : 'Enviar solicitud'),
          ),
        ],
      ),
    );
  }
}
