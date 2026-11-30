import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';

/// Pantalla 1 — Bienvenida y elección de rol.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionProvider>();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            const Icon(Icons.health_and_safety, size: 88, color: AppTheme.brand),
            const SizedBox(height: 12),
            Text('SmartCare & GeoTracker',
                textAlign: TextAlign.center,
                style: t.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Teleasistencia: ubicación en tiempo real, aviso de posibles caídas '
              'y botón SOS para personas que necesitan apoyo.',
              textAlign: TextAlign.center,
              style: t.bodyLarge,
            ),
            const SizedBox(height: 32),
            Text('¿Quién usará este teléfono?', style: t.titleLarge),
            const SizedBox(height: 12),
            _RoleCard(
              icon: Icons.elderly,
              title: 'Soy la persona que recibe apoyo',
              text: 'Este teléfono medirá la ubicación y el movimiento, y tendrá el botón SOS.',
              onTap: () => session.chooseRole(UserRole.monitored),
            ),
            const SizedBox(height: 12),
            _RoleCard(
              icon: Icons.family_restroom,
              title: 'Soy familiar o cuidador',
              text: 'Veré la ubicación en el mapa y recibiré las alertas.',
              onTap: () => session.chooseRole(UserRole.caregiver),
            ),
            const SizedBox(height: 24),
            const Text(
              'Aviso: prototipo académico (UNSA). No es un dispositivo médico ni '
              'reemplaza la atención profesional.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.icon, required this.title, required this.text, required this.onTap});
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(children: [
            Icon(icon, size: 48, color: AppTheme.brand),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(text),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}
