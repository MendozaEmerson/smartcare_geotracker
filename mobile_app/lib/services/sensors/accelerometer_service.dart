import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

import '../../models/accel_sample.dart';

/// Acceso al acelerómetro físico del teléfono.
///
/// Cadena interna:
///   chip MEMS (BMI/LSM/ICM...) → driver → Android SensorManager
///   (TYPE_ACCELEROMETER) → plugin sensors_plus (EventChannel) → Stream Dart.
///
/// Se usa `accelerometerEventStream` (incluye gravedad) y no
/// `userAccelerometerEventStream` (sin gravedad) porque el detector necesita
/// la gravedad para saber la ORIENTACIÓN del teléfono antes y después del
/// impacto.
class AccelerometerService {
  /// Periodo de muestreo solicitado. `gameInterval` = 20 ms ≈ 50 Hz, suficiente
  /// para captar un impacto (dura ~50–150 ms). Android lo trata como una
  /// SUGERENCIA: la frecuencia real se mide y se muestra en pantalla.
  static const Duration samplingPeriod = SensorInterval.gameInterval;

  final Stopwatch _clock = Stopwatch()..start();

  /// Flujo de muestras con marca de tiempo monotónica en ms.
  Stream<AccelSample> stream() => accelerometerEventStream(
        samplingPeriod: samplingPeriod,
      ).map((e) => AccelSample(_clock.elapsedMilliseconds, e.x, e.y, e.z));

  /// Reloj compartido para que las muestras simuladas usen la misma base.
  int nowMs() => _clock.elapsedMilliseconds;
}
