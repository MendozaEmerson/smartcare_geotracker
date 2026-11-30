import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/session_provider.dart';

/// Consentimiento informado de la persona monitoreada (o su representante).
/// Sin consentimiento la app no comparte ningún dato.
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _accepted = false;
  bool _byRepresentative = false;
  final _rep = TextEditingController();

  @override
  void dispose() {
    _rep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<SessionProvider>();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Consentimiento')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Antes de empezar', style: t.headlineSmall),
          const SizedBox(height: 12),
          const Text(
            'SmartCare compartirá con los familiares que TÚ aceptes:\n\n'
            '• Tu ubicación (mientras el monitoreo esté activo o cuando la pidan).\n'
            '• Avisos de posible caída, SOS y salida de zonas seguras.\n'
            '• El estado del teléfono (conectado, GPS encendido).\n\n'
            'No se envían los datos crudos del acelerómetro: el análisis se hace '
            'en este teléfono. Puedes desactivar el monitoreo, desvincular a un '
            'familiar o retirar este consentimiento en cualquier momento desde '
            'Configuración.\n\n'
            'Este es un prototipo académico: no es un dispositivo médico.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('Acepta un representante (familiar o tutor legal)'),
            value: _byRepresentative,
            onChanged: (v) => setState(() => _byRepresentative = v),
          ),
          if (_byRepresentative)
            TextField(
              controller: _rep,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Nombre del representante', border: OutlineInputBorder()),
            ),
          CheckboxListTile(
            value: _accepted,
            onChanged: (v) => setState(() => _accepted = v ?? false),
            title: const Text('He leído y acepto compartir esta información.'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: !_accepted || (_byRepresentative && _rep.text.trim().isEmpty)
                ? null
                : () => s.giveConsent(
                    byRepresentative: _byRepresentative,
                    representativeName: _byRepresentative ? _rep.text.trim() : null),
            child: const Text('Aceptar y continuar'),
          ),
        ],
      ),
    );
  }
}
