import 'dart:math' as math;

import '../../models/accel_sample.dart';

/// Escenarios del MODO DE PRUEBA.
///
/// IMPORTANTE: son señales SINTÉTICAS (generadas por fórmulas), no
/// grabaciones de caídas reales. Sirven para comprobar que la cadena
/// "muestras → detector → alerta" funciona sin que nadie tenga que caerse.
/// La validación real se hace en la Fase 8 con grabaciones CSV de actividades
/// controladas (ver documentation/testing).
enum SimScenario {
  standingStill,
  walking,
  sitDownHard,
  jump,
  fallAndLieStill,
  fallThenGetUp,
  phoneDroppedOnTable,
  phoneDroppedOnBed,
}

extension SimScenarioX on SimScenario {
  String get label => switch (this) {
        SimScenario.standingStill => 'De pie, quieto',
        SimScenario.walking => 'Caminar',
        SimScenario.sitDownHard => 'Sentarse bruscamente',
        SimScenario.jump => 'Saltar',
        SimScenario.fallAndLieStill => 'Caída + quedar en el suelo',
        SimScenario.fallThenGetUp => 'Caída + levantarse',
        SimScenario.phoneDroppedOnTable => 'Teléfono cae a la mesa',
        SimScenario.phoneDroppedOnBed => 'Teléfono cae a la cama',
      };

  /// Lo que el detector DEBERÍA responder (oráculo de prueba).
  bool get expectedFall => switch (this) {
        SimScenario.fallAndLieStill => true,
        // Limitación conocida: el detector no distingue "se cayó el teléfono"
        // de "se cayó la persona". Se documenta como falso positivo esperado.
        SimScenario.phoneDroppedOnTable => true,
        // Prueba de campo reportada por el equipo: soltar el teléfono sobre la
        // cama. Hay caída libre e impacto, pero el colchón hace rebotar el
        // teléfono 1–2 s. Con la ventana deslizante debe detectarse.
        SimScenario.phoneDroppedOnBed => true,
        _ => false,
      };
}

/// Genera señales triaxiales sintéticas a [rateHz] muestras por segundo.
///
/// Convención: teléfono en el bolsillo del pantalón, vertical (eje y hacia
/// arriba) mientras la persona está de pie; tumbado (eje z vertical) tras la
/// caída.
class FallSimulator {
  FallSimulator({this.rateHz = 50, int seed = 42}) : _rnd = math.Random(seed);

  final int rateHz;
  final math.Random _rnd;
  static const double g = AccelSample.standardGravity;

  int get _dtMs => (1000 / rateHz).round();

  List<AccelSample> generate(SimScenario scenario, {int startMs = 0}) {
    final b = _Builder(startMs, _dtMs, _rnd);
    switch (scenario) {
      case SimScenario.standingStill:
        b.hold(const _V(0, g, 0), 6000);
      case SimScenario.walking:
        b.walk(6000);
      case SimScenario.sitDownHard:
        b.hold(const _V(0, g, 0), 2500);
        b.transition(const _V(0, g, 0), const _V(0, g * 0.75, 0), 250);
        b.spike(const _V(0, g, 0), 1.8 * g, 80); // golpe < 2.5 g
        // Sentado: el muslo queda horizontal → el teléfono gira ~80°.
        b.hold(_V(0, g * math.cos(80 * math.pi / 180),
            g * math.sin(80 * math.pi / 180)), 4000);
      case SimScenario.jump:
        b.hold(const _V(0, g, 0), 2500);
        b.transition(const _V(0, g, 0), const _V(0, g * 0.1, 0), 80);
        b.hold(const _V(0, g * 0.1, 0), 300); // en el aire
        b.spike(const _V(0, g, 0), 3.2 * g, 80); // aterrizaje
        b.bounce(const _V(0, g, 0), 400);
        b.walk(5500); // sigue de pie y caminando
      case SimScenario.fallAndLieStill:
        _fall(b);
        b.hold(const _V(0.6, 0.8, g), 4500, noise: 0.06); // tumbado, quieto
      case SimScenario.fallThenGetUp:
        _fall(b);
        b.hold(const _V(0.6, 0.8, g), 400, noise: 0.06);
        b.transition(const _V(0.6, 0.8, g), const _V(0, g, 0), 900, noise: 2.5);
        b.walk(5500);
      case SimScenario.phoneDroppedOnTable:
        b.hold(const _V(0, g, 0), 2500, noise: 0.05);
        b.transition(const _V(0, g, 0), const _V(0, 0.3, 0), 60);
        b.hold(const _V(0, 0.3, 0), 380, noise: 0.05);
        b.spike(const _V(0, 0, g), 4.5 * g, 40);
        b.bounce(const _V(0, 0, g), 300);
        b.hold(const _V(0, 0, g), 4500, noise: 0.02); // pantalla arriba
      case SimScenario.phoneDroppedOnBed:
        b.hold(const _V(2, 9.5, 1), 2500, noise: 0.2); // en la mano
        b.transition(const _V(2, 9.5, 1), const _V(0, 0.4, 0), 60);
        b.hold(const _V(0, 0.4, 0), 400, noise: 0.05); // ~1 m de caída
        b.spike(const _V(0, 0, g), 3.2 * g, 120); // colchón: golpe más suave
        b.softBounce(const _V(0, 0, g), 2200); // rebotes largos del colchón
        b.hold(const _V(0, 0, g), 4000, noise: 0.03);
    }
    return b.samples;
  }

  void _fall(_Builder b) {
    b.hold(const _V(0, g, 0), 2500);
    // Pérdida de equilibrio: |a| baja hacia ~0.2 g en ~0.35 s.
    b.transition(const _V(0, g, 0), const _V(0.3, 0.9, 0.9), 150);
    b.hold(const _V(0.3, 0.9, 0.9), 250);
    // Impacto contra el suelo: pico ~3.6 g repartido en los ejes.
    b.spike(const _V(0.4, 0.5, g), 3.6 * g, 100);
    b.bounce(const _V(0.6, 0.8, g), 600);
  }
}

class _V {
  final double x, y, z;
  const _V(this.x, this.y, this.z);
  double get n => math.sqrt(x * x + y * y + z * z);
  _V scale(double k) => _V(x * k, y * k, z * k);
  _V lerp(_V o, double t) =>
      _V(x + (o.x - x) * t, y + (o.y - y) * t, z + (o.z - z) * t);
}

class _Builder {
  _Builder(this.t, this.dt, this.rnd);
  int t;
  final int dt;
  final math.Random rnd;
  final List<AccelSample> samples = [];

  double _noise(double amp) => (rnd.nextDouble() * 2 - 1) * amp;

  void _emit(_V v, double noise) {
    samples.add(AccelSample(t, v.x + _noise(noise), v.y + _noise(noise),
        v.z + _noise(noise)));
    t += dt;
  }

  void hold(_V v, int ms, {double noise = 0.15}) {
    for (var e = 0; e < ms; e += dt) {
      _emit(v, noise);
    }
  }

  void transition(_V a, _V b, int ms, {double noise = 0.15}) {
    final n = math.max(1, ms ~/ dt);
    for (var i = 0; i < n; i++) {
      _emit(a.lerp(b, (i + 1) / n), noise);
    }
  }

  /// Pico de impacto con forma triangular hasta [peak] m/s² en la dirección
  /// de [dir].
  void spike(_V dir, double peak, int ms) {
    // n impar para que la muestra central alcance exactamente el pico.
    final n = math.max(3, ms ~/ dt) | 1;
    final unit = dir.scale(1 / dir.n);
    for (var i = 0; i < n; i++) {
      final k = 1 - (2 * i / (n - 1) - 1).abs(); // 0 → 1 → 0
      final mag = AccelSample.standardGravity + (peak - 9.8) * k;
      _emit(unit.scale(mag), 0.3);
    }
  }

  /// Oscilación amortiguada alrededor de [rest] (rebotes tras el golpe).
  void bounce(_V rest, int ms) {
    for (var e = 0; e < ms; e += dt) {
      final amp = 6 * math.exp(-e / 150) * math.sin(e / 25);
      _emit(rest.scale(1 + amp / 9.8), 0.3);
    }
  }

  /// Rebotes de una superficie blanda: oscilación lenta y amplia que se
  /// amortigua en ~2.5 s (con la ventana fija antigua se descartaba).
  void softBounce(_V rest, int ms) {
    for (var e = 0; e < ms; e += dt) {
      final amp = 12 * math.exp(-e / 1000) * math.sin(e / 45);
      _emit(rest.scale(1 + amp / 9.8), 0.3);
    }
  }

  /// Caminata: oscilación vertical ~1.8 pasos/s y balanceo lateral.
  void walk(int ms) {
    final start = t;
    for (var e = 0; e < ms; e += dt) {
      final s = (t - start) / 1000.0;
      final y = AccelSample.standardGravity + 3.0 * math.sin(2 * math.pi * 1.8 * s);
      final x = 1.2 * math.sin(2 * math.pi * 0.9 * s);
      final z = 1.0 * math.cos(2 * math.pi * 1.8 * s);
      _emit(_V(x, y, z), 0.4);
    }
  }
}
