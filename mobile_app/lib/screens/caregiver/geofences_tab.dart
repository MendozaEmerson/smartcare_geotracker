import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/geofence.dart';
import '../../providers/caregiver_provider.dart';
import '../../widgets/care_map.dart';

/// Pantalla 8 — Configuración de geocercas (zonas seguras).
class GeofencesTab extends StatelessWidget {
  const GeofencesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final cg = context.watch<CaregiverProvider>();
    return Scaffold(
      body: cg.geofences.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No hay zonas seguras. Crea una (por ejemplo "Casa") y recibirás '
                  'una alerta si la persona sale de ella.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              children: [
                for (final g in cg.geofences)
                  ListTile(
                    leading: Icon(Icons.fence, color: g.active ? Colors.green : Colors.grey),
                    title: Text(g.name),
                    subtitle: Text('Radio ${g.radiusM.toStringAsFixed(0)} m · '
                        '${g.lat.toStringAsFixed(5)}, ${g.lng.toStringAsFixed(5)}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Switch(
                        value: g.active,
                        onChanged: (v) => cg.upsertGeofence(g.copyWith(active: v)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => cg.deleteGeofence(g.id),
                      ),
                    ]),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => GeofenceEditorScreen(existing: g))),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'newfence',
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const GeofenceEditorScreen())),
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Nueva zona'),
      ),
    );
  }
}

/// Editor: mantener pulsado sobre el mapa para fijar el centro; deslizar
/// para el radio.
class GeofenceEditorScreen extends StatefulWidget {
  const GeofenceEditorScreen({super.key, this.existing});
  final Geofence? existing;

  @override
  State<GeofenceEditorScreen> createState() => _GeofenceEditorScreenState();
}

class _GeofenceEditorScreenState extends State<GeofenceEditorScreen> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name ?? 'Casa');
  LatLng? _center;
  late double _radius = widget.existing?.radiusM ?? 150;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _center = LatLng(e.lat, e.lng);
    } else {
      final fix = context.read<CaregiverProvider>().lastFix;
      if (fix != null) _center = toLatLng(fix);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cg = context.read<CaregiverProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Nueva zona segura' : 'Editar zona')),
      body: Column(children: [
        Expanded(
          child: CareMap(
            fix: cg.lastFix,
            geofences: cg.geofences.where((g) => g.id != widget.existing?.id).toList(),
            draftCenter: _center,
            draftRadiusM: _radius,
            onLongPress: (p) => setState(() => _center = p),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Mantén pulsado sobre el mapa para marcar el centro de la zona.'),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            Text('Radio: ${_radius.toStringAsFixed(0)} m'),
            Slider(
              value: _radius,
              min: 50,
              max: 2000,
              divisions: 39,
              onChanged: (v) => setState(() => _radius = v),
            ),
            FilledButton(
              onPressed: _center == null
                  ? null
                  : () async {
                      final nav = Navigator.of(context);
                      await cg.upsertGeofence(Geofence(
                        id: widget.existing?.id ?? const Uuid().v4().substring(0, 8),
                        name: _name.text.trim().isEmpty ? 'Zona' : _name.text.trim(),
                        lat: _center!.latitude,
                        lng: _center!.longitude,
                        radiusM: _radius,
                        active: widget.existing?.active ?? true,
                      ));
                      nav.pop();
                    },
              child: const Text('Guardar y enviar al dispositivo'),
            ),
          ]),
        ),
      ]),
    );
  }
}
