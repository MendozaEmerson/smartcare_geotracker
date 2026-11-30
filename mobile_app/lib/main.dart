import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'providers/caregiver_provider.dart';
import 'providers/device_link_provider.dart';
import 'providers/sensor_node_provider.dart';
import 'providers/session_provider.dart';
import 'routes/app_gate.dart';
import 'screens/emergency/emergency_screen.dart';
import 'screens/sensor_lab/fall_countdown_overlay.dart';
import 'services/cloud/firebase_services.dart';
import 'services/storage/settings_store.dart';

/// Punto de entrada de SmartCare & GeoTracker.
///
/// Una sola app con dos roles (elegidos en la bienvenida):
///  - Persona monitoreada → nodo sensor IoT (GPS, acelerómetro, SOS).
///  - Familiar/cuidador → mapa, alertas, historial y geocercas.
///
/// Ejecutar (con credenciales opcionales, nunca escritas en el código):
///   flutter run --dart-define-from-file=config/env.json
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SettingsStore.open();
  final cloud = FirebaseServices();
  await cloud.init();
  final session = SessionProvider(store, cloud);
  await session.load();
  final node = SensorNodeProvider();
  runApp(SmartCareApp(
    session: session,
    node: node,
    link: DeviceLinkProvider(store: store, cloud: cloud, node: node, session: session),
    caregiver: CaregiverProvider(store: store, cloud: cloud, session: session),
  ));
}

class SmartCareApp extends StatelessWidget {
  const SmartCareApp({
    super.key,
    required this.session,
    required this.node,
    required this.link,
    required this.caregiver,
  });

  final SessionProvider session;
  final SensorNodeProvider node;
  final DeviceLinkProvider link;
  final CaregiverProvider caregiver;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider.value(value: node),
        ChangeNotifierProvider.value(value: link),
        ChangeNotifierProvider.value(value: caregiver),
      ],
      child: MaterialApp(
        title: 'SmartCare & GeoTracker',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const AppGate(),
        // Capas globales: aparecen sobre CUALQUIER pantalla.
        builder: (context, child) => _GlobalOverlays(child: child ?? const SizedBox()),
      ),
    );
  }
}

/// Pantalla "¿Estás bien?" (persona) y pantalla de emergencia (cuidador).
class _GlobalOverlays extends StatelessWidget {
  const _GlobalOverlays({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final node = context.watch<SensorNodeProvider>();
    final cg = context.watch<CaregiverProvider>();
    return Stack(children: [
      child,
      if (session.role == UserRole.monitored && node.countdown != null)
        Positioned.fill(
          child: FallCountdownOverlay(
            secondsLeft: node.countdown!,
            total: SensorNodeProvider.confirmationSeconds,
            simulated: node.pendingIsSimulated,
            onImOk: node.cancelPendingAlert,
            onNeedHelp: node.confirmPendingAlertNow,
          ),
        ),
      if (session.role == UserRole.caregiver && cg.activeAlarm != null)
        Positioned.fill(
          child: EmergencyScreen(
            event: cg.activeAlarm!,
            personName: cg.device?.name ?? 'Persona',
            onAcknowledge: cg.acknowledgeAlarm,
          ),
        ),
    ]);
  }
}
