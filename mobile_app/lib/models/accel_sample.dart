import 'dart:math' as math;

/// Una muestra del acelerómetro triaxial.
///
/// - [tMs]: instante de la muestra en milisegundos (reloj monotónico, no hora
///   del día). Solo importan las DIFERENCIAS entre muestras.
/// - [x], [y], [z]: aceleración en m/s² INCLUYENDO la gravedad, tal como la
///   entrega el sensor de Android (TYPE_ACCELEROMETER).
///
/// Ejes del teléfono (vertical, pantalla hacia ti):
///   x → hacia la derecha, y → hacia arriba, z → sale de la pantalla.
/// En reposo y de pie, el sensor marca ≈ (0, 9.8, 0): mide la reacción contra
/// la gravedad, no una caída.
class AccelSample {
  final int tMs;
  final double x;
  final double y;
  final double z;

  const AccelSample(this.tMs, this.x, this.y, this.z);

  /// Magnitud del vector (SVM, *Signal Vector Magnitude*):
  /// |a| = √(x² + y² + z²). No depende de cómo esté orientado el teléfono.
  double get magnitude => math.sqrt(x * x + y * y + z * z);

  /// Magnitud expresada en "g" (1 g = 9.80665 m/s²).
  double get magnitudeG => magnitude / standardGravity;

  static const double standardGravity = 9.80665;

  /// Fila CSV: t_ms,x,y,z,mag
  String toCsvRow() =>
      '$tMs,${x.toStringAsFixed(4)},${y.toStringAsFixed(4)},'
      '${z.toStringAsFixed(4)},${magnitude.toStringAsFixed(4)}';

  Map<String, dynamic> toJson() => {
        't': tMs,
        'x': double.parse(x.toStringAsFixed(3)),
        'y': double.parse(y.toStringAsFixed(3)),
        'z': double.parse(z.toStringAsFixed(3)),
      };
}
