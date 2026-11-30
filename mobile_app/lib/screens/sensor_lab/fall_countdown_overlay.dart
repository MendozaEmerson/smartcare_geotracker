import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Pantalla completa "¿Estás bien?" que aparece al detectar una posible
/// caída. Si nadie responde en N segundos, se emite la alerta.
/// Es la principal defensa contra falsos positivos del algoritmo.
class FallCountdownOverlay extends StatelessWidget {
  const FallCountdownOverlay({
    super.key,
    required this.secondsLeft,
    required this.total,
    required this.simulated,
    required this.onImOk,
    required this.onNeedHelp,
  });

  final int secondsLeft;
  final int total;
  final bool simulated;
  final VoidCallback onImOk;
  final VoidCallback onNeedHelp;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.emergency,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (simulated)
                Container(
                  padding: const EdgeInsets.all(8),
                  color: Colors.black26,
                  child: const Text('MODO DE PRUEBA — evento simulado',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              const SizedBox(height: 16),
              const Icon(Icons.personal_injury, size: 80, color: Colors.white),
              const SizedBox(height: 16),
              const Text('Detectamos una posible caída',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('¿Estás bien?',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
              const SizedBox(height: 24),
              Center(
                child: SizedBox(
                  width: 140,
                  height: 140,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: secondsLeft / total,
                        strokeWidth: 10,
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                    Text('$secondsLeft',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 56, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              const Text('Si no respondes, avisaremos a tu familiar con tu ubicación.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 16)),
              const SizedBox(height: 32),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.ok,
                  minimumSize: const Size.fromHeight(72),
                  textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                onPressed: onImOk,
                icon: const Icon(Icons.check_circle, size: 32),
                label: const Text('Estoy bien'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white, width: 2),
                  minimumSize: const Size.fromHeight(64),
                  textStyle: const TextStyle(fontSize: 20),
                ),
                onPressed: onNeedHelp,
                icon: const Icon(Icons.sos),
                label: const Text('Necesito ayuda ahora'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
