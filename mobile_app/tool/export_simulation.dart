// Exporta la salida REAL del detector sobre los escenarios SINTÉTICOS del
// modo de prueba, para documentar el artículo (tablas y figuras).
//
// Uso (desde mobile_app/):
//   dart run tool/export_simulation.dart ../documentation/ieee_article/data
//
// Genera:
//   sim_<escenario>.csv     t_ms,x,y,z,mag (señal sintética de 50 Hz)
//   sim_summary.csv         resultado del detector por escenario
//
// No usa sensores ni Flutter: solo el simulador y el detector (Dart puro).

import 'dart:io';

import 'package:smartcare_geotracker/services/fall_detection/fall_detector.dart';
import 'package:smartcare_geotracker/services/fall_detection/fall_simulator.dart';

void main(List<String> args) {
  final outDir = Directory(args.isNotEmpty ? args.first : 'sim_out')
    ..createSync(recursive: true);
  final summary = StringBuffer(
      'scenario,label,expected_fall,detected_fall,n_samples,duration_ms,'
      'max_g,min_g,candidates,peak_g,free_fall_ms,angle_deg,post_std,reason\n');

  for (final sc in SimScenario.values) {
    final samples = FallSimulator(seed: 7).generate(sc);
    final det = FallDetector();
    FallAnalysis? last;
    var detected = false;
    var candidates = 0;
    for (final s in samples) {
      for (final e in det.addSample(s)) {
        if (e is FallDetected) {
          detected = true;
          candidates++;
          last = e.analysis;
        } else if (e is CandidateRejected) {
          candidates++;
          last ??= e.analysis;
        }
      }
    }
    final mags = samples.map((s) => s.magnitudeG);
    final csv = StringBuffer('t_ms,x,y,z,mag\n');
    for (final s in samples) {
      csv.writeln(s.toCsvRow());
    }
    File('${outDir.path}/sim_${sc.name}.csv').writeAsStringSync(csv.toString());

    String f(num? v, [int d = 2]) => v == null ? '' : v.toStringAsFixed(d);
    summary.writeln([
      sc.name,
      '"${sc.label}"',
      sc.expectedFall,
      detected,
      samples.length,
      samples.last.tMs - samples.first.tMs,
      f(mags.reduce((a, b) => a > b ? a : b)),
      f(mags.reduce((a, b) => a < b ? a : b)),
      candidates,
      f(last?.peakG),
      last?.freeFallMs ?? '',
      f(last?.orientationChangeDeg, 1),
      f(last?.postImpactStd, 3),
      '"${last?.rejectionReason ?? ''}"',
    ].join(','));
  }
  File('${outDir.path}/sim_summary.csv').writeAsStringSync(summary.toString());
  stdout.write(summary);
}
