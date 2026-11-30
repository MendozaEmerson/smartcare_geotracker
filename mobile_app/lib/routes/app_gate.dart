import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/session_provider.dart';
import '../screens/auth/auth_screen.dart';
import '../screens/caregiver/caregiver_home_screen.dart';
import '../screens/monitored/consent_screen.dart';
import '../screens/monitored/monitored_home_screen.dart';
import '../screens/welcome/welcome_screen.dart';

/// Decide qué pantalla mostrar según el estado de la sesión:
///
///   sin rol ──► Bienvenida
///   rol, sin sesión ──► Inicio de sesión / registro
///   persona sin consentimiento ──► Consentimiento
///   persona ──► Panel del nodo     cuidador ──► Panel del cuidador
class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    if (s.role == null) return const WelcomeScreen();
    if (!s.signedIn) return const AuthScreen();
    if (s.role == UserRole.monitored) {
      if (!s.hasConsent) return const ConsentScreen();
      return const MonitoredHomeScreen();
    }
    return const CaregiverHomeScreen();
  }
}
