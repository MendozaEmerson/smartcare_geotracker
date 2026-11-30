// Pruebas unitarias del detector de caídas (se ejecutan en el PC, sin
// teléfono):   flutter test
//
// Cada escenario sintético del FallSimulator declara su resultado esperado
// (expectedFall). Si alguien cambia un umbral y rompe un caso, la prueba falla.

import 'package:flutter_test/flutter_test.dart';
import 'package:smartcare_geotracker/models/accel_sample.dart';
import 'package:smartcare_geotracker/services/fall_detection/fall_detection_config.dart';
import 'package:smartcare_geotracker/services/fall_detection/fall_detector.dart';
import 'package:smartcare_geotracker/services/fall_detection/fall_simulator.dart';

/// Pasa todas las muestras por el detector y devuelve los eventos relevantes.
({List<FallAnalysis> falls, List<FallAnalysis> rejected}) run(
    List<AccelSample> samples,
    {FallDetectionConfig config = const FallDetectionConfig()}) {
  final d = FallDetector(config: config);
  final falls = <FallAnalysis>[];
  final rejected = <FallAnalysis>[];
  for (final s in samples) {
    for (final e in d.addSample(s)) {
      if (e is FallDetected) falls.add(e.analysis);
      if (e is CandidateRejected) rejected.add(e.analysis);
    }
  }
  return (falls: falls, rejected: rejected);
}

void main() {
  group('Escenarios sintéticos (oráculo = expectedFall)', () {
    for (final sc in SimScenario.values) {
      test('${sc.label} → ${sc.expectedFall ? "caída" : "sin caída"}', () {
        final r = run(FallSimulator(seed: 7).generate(sc));
        expect(r.falls.isNotEmpty, sc.expectedFall,
            reason: 'falls=${r.falls.map((a) => a.toJson())} '
                'rejected=${r.rejected.map((a) => a.toJson())}');
      });
    }
  });

  test('La caída detectada reporta pico, caída libre y cambio de postura', () {
    final r = run(FallSimulator().generate(SimScenario.fallAndLieStill));
    expect(r.falls, hasLength(1));
    final a = r.falls.single;
    expect(a.peakG, greaterThan(2.5));
    expect(a.freeFallMs, greaterThanOrEqualTo(60));
    expect(a.orientationChangeDeg, greaterThan(60));
    expect(a.postImpactStd, lessThan(1.2));
  });

  test('Saltar: el impacto se analiza pero se descarta por movimiento', () {
    final r = run(FallSimulator().generate(SimScenario.jump));
    expect(r.falls, isEmpty);
    expect(r.rejected, isNotEmpty);
    expect(r.rejected.first.rejectionReason, contains('movimiento'));
  });

  test('Sin caída libre previa, un golpe no se analiza si requireFreeFall', () {
    // Golpe seco de 3 g sobre teléfono quieto (palmada al bolsillo).
    final samples = <AccelSample>[
      for (var t = 0; t < 3000; t += 20) AccelSample(t, 0, 9.8, 0),
      const AccelSample(3000, 0, 29.4, 0),
      for (var t = 3020; t < 7000; t += 20) AccelSample(t, 0, 0, 9.8),
    ];
    expect(run(samples).falls, isEmpty);
    // Si se desactiva la exigencia, el mismo patrón sí se considera caída.
    expect(
        run(samples,
                config: const FallDetectionConfig(requireFreeFall: false))
            .falls,
        hasLength(1));
  });

  test('Cooldown: una sola caída no genera alertas repetidas', () {
    final sim = FallSimulator();
    final first = sim.generate(SimScenario.fallAndLieStill);
    final more = sim.generate(SimScenario.standingStill,
        startMs: first.last.tMs + 20);
    final r = run([...first, ...more]);
    expect(r.falls, hasLength(1));
  });

  test('Funciona con frecuencia de muestreo irregular (25 Hz)', () {
    final r = run(FallSimulator(rateHz: 25).generate(SimScenario.fallAndLieStill));
    expect(r.falls, hasLength(1));
  });
}
