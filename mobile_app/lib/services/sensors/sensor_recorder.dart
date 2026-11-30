import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../models/accel_sample.dart';

/// Graba muestras del acelerómetro en un archivo CSV para los experimentos
/// de la Fase 8 (calibrar umbrales con datos reales: caminar, sentarse,
/// caída controlada sobre colchón, etc.).
///
/// Archivo: Android/data/pe.edu.unsa.smartcare_geotracker/files/recordings/
/// Accesible conectando el teléfono por USB al PC.
class SensorRecorder {
  final List<AccelSample> _buffer = [];
  String? _label;
  bool get isRecording => _label != null;
  int get count => _buffer.length;

  /// Límite de seguridad: 10 minutos a 50 Hz.
  static const int maxSamples = 30000;

  void start(String label) {
    _buffer.clear();
    _label = label;
  }

  void add(AccelSample s) {
    if (_label != null && _buffer.length < maxSamples) _buffer.add(s);
  }

  /// Detiene y guarda. Devuelve la ruta del archivo creado.
  Future<String> stopAndSave() async {
    final label = _label ?? 'sin_etiqueta';
    _label = null;
    final base =
        await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/recordings');
    await dir.create(recursive: true);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final safe = label.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File('${dir.path}/${stamp}_$safe.csv');
    final sb = StringBuffer('# etiqueta=$label, muestras=${_buffer.length}\n')
      ..writeln('t_ms,x,y,z,mag');
    final t0 = _buffer.isEmpty ? 0 : _buffer.first.tMs;
    for (final s in _buffer) {
      sb.writeln(AccelSample(s.tMs - t0, s.x, s.y, s.z).toCsvRow());
    }
    await file.writeAsString(sb.toString());
    _buffer.clear();
    return file.path;
  }
}
