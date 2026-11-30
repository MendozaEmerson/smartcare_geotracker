import 'dart:math' as math;

/// Utilidades matemáticas pequeñas para procesar el acelerómetro.
/// Se mantienen sin dependencias para poder probarlas con `flutter test`.
class Vec3 {
  final double x, y, z;
  const Vec3(this.x, this.y, this.z);

  double get norm => math.sqrt(x * x + y * y + z * z);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  /// Ángulo entre dos vectores en grados (0°–180°).
  ///
  /// Si [this] es la gravedad medida ANTES de la caída y [o] la medida
  /// DESPUÉS, el ángulo indica cuánto cambió la orientación del teléfono
  /// (ej.: de pie → acostado ≈ 90°).
  double angleToDeg(Vec3 o) {
    final n = norm * o.norm;
    if (n == 0) return 0;
    final c = (dot(o) / n).clamp(-1.0, 1.0);
    return math.acos(c) * 180 / math.pi;
  }

  @override
  String toString() =>
      '(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, ${z.toStringAsFixed(2)})';
}

/// Media aritmética. Devuelve 0 para listas vacías.
double mean(Iterable<double> v) {
  var s = 0.0;
  var n = 0;
  for (final e in v) {
    s += e;
    n++;
  }
  return n == 0 ? 0 : s / n;
}

/// Desviación estándar poblacional: mide cuánto "se mueve" la señal.
/// Persona quieta → valor pequeño (< 0.5 m/s²); caminando → 2–4 m/s².
double stdDev(Iterable<double> v) {
  final list = v.toList(growable: false);
  if (list.length < 2) return 0;
  final m = mean(list);
  var acc = 0.0;
  for (final e in list) {
    acc += (e - m) * (e - m);
  }
  return math.sqrt(acc / list.length);
}
