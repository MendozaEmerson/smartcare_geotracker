import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/node_event.dart';
import '../../providers/caregiver_provider.dart';
import '../../widgets/status_chip.dart';
import '../settings/settings_screen.dart';
import 'alerts_tab.dart';
import 'device_tab.dart';
import 'geofences_tab.dart';
import 'map_tab.dart';
import 'pair_screen.dart';

/// Pantalla 4 (rol cuidador) — Panel principal con pestañas:
/// Mapa (5) · Alertas/Historial (7) · Geocercas (8) · Dispositivo (6).
class CaregiverHomeScreen extends StatefulWidget {
  const CaregiverHomeScreen({super.key});

  @override
  State<CaregiverHomeScreen> createState() => _CaregiverHomeScreenState();
}

class _CaregiverHomeScreenState extends State<CaregiverHomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => context.read<CaregiverProvider>().start());
  }

  @override
  Widget build(BuildContext context) {
    final cg = context.watch<CaregiverProvider>();
    final d = cg.device;
    if (d == null) return const PairScreen();
    final online = cg.status.online;
    return Scaffold(
      appBar: AppBar(
        title: Text(d.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: StatusChip(
              icon: online ? Icons.circle : Icons.circle_outlined,
              label: online ? 'En línea' : 'Sin conexión',
              color: online ? AppTheme.ok : AppTheme.emergency,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [MapTab(), AlertsTab(), GeofencesTab(), DeviceTab()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.map), label: 'Mapa'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: cg.events.any((e) =>
                  e.type.isEmergency && DateTime.now().difference(e.time).inHours < 24),
              child: const Icon(Icons.notifications),
            ),
            label: 'Alertas',
          ),
          const NavigationDestination(icon: Icon(Icons.fence), label: 'Geocercas'),
          const NavigationDestination(icon: Icon(Icons.phone_android), label: 'Dispositivo'),
        ],
      ),
    );
  }
}
