import 'dart:collection';
import 'dart:math' as math;

import '../../models/accel_sample.dart';
import '../../utils/vector_math.dart';
import 'fall_detection_config.dart';

/// Estados de la máquina de estados del detector.
enum DetectorState {
  /// Vigilando: buscando caída libre o impacto.
  idle,

  /// Hubo un impacto; se espera a que terminen los rebotes.
  settling,

  /// Se mide si la persona quedó quieta y si cambió su orientación.
  checkingStillness,

  /// Tras una detección: pausa para no repetir la misma alerta.
  cooldown,
}

extension DetectorStateX on DetectorState {
  String get label => switch (this) {
        DetectorState.idle => 'Vigilando',
        DetectorState.settling => 'Impacto: esperando rebotes',
        DetectorState.checkingStillness => 'Verificando quietud y postura',
        DetectorState.cooldown => 'Pausa post-detección',
      };
}

/// Resultado del análisis de un impacto candidato.
class FallAnalysis {
  final int impactTimeMs;
  final double peakG;
  final int freeFallMs;
  final double orientationChangeDeg;
  final double postImpactStd;
  final bool isFall;

  /// Si [isFall] es false, motivo legible del descarte.
  final String? rejectionReason;

  const FallAnalysis({
    required this.impactTimeMs,
    required this.peakG,
    required this.freeFallMs,
    required this.orientationChangeDeg,
    required this.postImpactStd,
    required this.isFall,
    this.rejectionReason,
  });

  Map<String, dynamic> toJson() => {
        'peak_g': double.parse(peakG.toStringAsFixed(2)),
        'free_fall_ms': freeFallMs,
        'angle_deg': double.parse(orientationChangeDeg.toStringAsFixed(1)),
        'post_std': double.parse(postImpactStd.toStringAsFixed(3)),
        'is_fall': isFall,
        if (rejectionReason != null) 'reason': rejectionReason,
      };
}

/// Eventos que emite el detector al procesar muestras.
sealed class DetectorEvent {
  const DetectorEvent();
}

class DetectorStateChanged extends DetectorEvent {
  final DetectorState state;
  const DetectorStateChanged(this.state);
}

class FallDetected extends DetectorEvent {
  final FallAnalysis analysis;
  const FallDetected(this.analysis);
}

class CandidateRejected extends DetectorEvent {
  final FallAnalysis analysis;
  const CandidateRejected(this.analysis);
}

/// Detector de POSIBLES caídas por umbrales + validación post-impacto.
///
/// Algoritmo (4 fases; detalle en 04_nodo_sensor.md):
///
///   |a| (g)
///    3 ┤           ▲ IMPACTO (> 2.5 g)
///    2 ┤           █
///    1 ┤━━━━━━━╮   █ ╭╮╭─ rebotes ─╮━━━━━━━━━━━━━━  ← quieto (std baja)
///  0.6 ┤- - - -│- -█-╰╯- - - - - - - - - - - - - -
///    0 ┤       ╰─╯ ← CAÍDA LIBRE (< 0.6 g)
///      └────────────────────────────────────────── t
///        de pie   │ caída │settle│ busca 1.5 s quietos (hasta 4 s)
///
/// Una caída se confirma solo si se cumplen TODAS las condiciones:
///  1. (opcional) caída libre ≥ minFreeFallMs,
///  2. impacto > impactThresholdG poco después,
///  3. quietud posterior: alguna ventana de 1.5 s con desviación estándar
///     baja dentro de los 4 s siguientes (tolera rebotes en la cama) y
///  4. cambio de orientación ≥ minOrientationChangeDeg.
///
/// Es una clase Dart PURA (sin Flutter ni sensores): recibe muestras y
/// devuelve eventos. Por eso la misma lógica se prueba con `flutter test`,
/// se alimenta con datos simulados y se portó a C++ en el firmware ESP32.
class FallDetector {
  FallDetector({this._config = const FallDetectionConfig()});

  FallDetectionConfig _config;
  FallDetectionConfig get config => _config;
  set config(FallDetectionConfig c) {
    _config = c;
    reset();
  }

  DetectorState _state = DetectorState.idle;
  DetectorState get state => _state;

  /// Historial corto (últimos ~3 s) para calcular la orientación previa.
  final Queue<AccelSample> _history = Queue();
  static const int _historyMs = 3000;

  // Caída libre
  int? _freeFallStartMs;
  int? _lastFreeFallEndMs;
  int _lastFreeFallDurationMs = 0;

  // Impacto en análisis
  int _impactMs = 0;
  double _peakG = 0;
  int _impactFreeFallMs = 0;
  Vec3? _preOrientation;
  final List<AccelSample> _stillWindow = [];
  double _minStdSeen = double.infinity;
  int _phaseStartMs = 0;

  void reset() {
    _state = DetectorState.idle;
    _history.clear();
    _freeFallStartMs = null;
    _lastFreeFallEndMs = null;
    _lastFreeFallDurationMs = 0;
    _stillWindow.clear();
  }

  /// Procesa UNA muestra y devuelve los eventos producidos (normalmente
  /// ninguno). Las muestras deben llegar en orden de tiempo.
  List<DetectorEvent> addSample(AccelSample s) {
    final events = <DetectorEvent>[];
    _history.addLast(s);
    while (_history.isNotEmpty && s.tMs - _history.first.tMs > _historyMs) {
      _history.removeFirst();
    }
    final g = s.magnitudeG;

    switch (_state) {
      case DetectorState.idle:
        _trackFreeFall(s, g);
        if (g >= _config.impactThresholdG) {
          // _trackFreeFall ya cerró una caída libre que terminara justo en
          // esta muestra, así que basta con mirar la última registrada.
          final ffRecent = _lastFreeFallEndMs != null &&
              s.tMs - _lastFreeFallEndMs! <= _config.freeFallToImpactMaxMs;
          if (!_config.requireFreeFall || ffRecent) {
            _impactMs = s.tMs;
            _peakG = g;
            _impactFreeFallMs = ffRecent ? _lastFreeFallDurationMs : 0;
            _preOrientation = _orientationBefore(s.tMs);
            _phaseStartMs = s.tMs;
            _go(DetectorState.settling, events);
          }
        }
      case DetectorState.settling:
        _peakG = math.max(_peakG, g);
        if (s.tMs - _phaseStartMs >= _config.settleMs) {
          _stillWindow.clear();
          _minStdSeen = double.infinity;
          _phaseStartMs = s.tMs;
          _go(DetectorState.checkingStillness, events);
        }
      case DetectorState.checkingStillness:
        // Ventana DESLIZANTE: se conservan solo las últimas
        // stillnessWindowMs de muestras y se evalúa en cada muestra.
        _stillWindow.add(s);
        while (_stillWindow.isNotEmpty &&
            s.tMs - _stillWindow.first.tMs > _config.stillnessWindowMs) {
          _stillWindow.removeAt(0);
        }
        final windowFull = s.tMs - _phaseStartMs >= _config.stillnessWindowMs;
        if (windowFull) {
          final std = stdDev(_stillWindow.map((e) => e.magnitude));
          if (std < _minStdSeen) _minStdSeen = std;
          if (std <= _config.stillnessMaxStd) {
            // Primera ventana quieta: decidir según la postura.
            final analysis = _evaluate(std);
            if (analysis.isFall) {
              events.add(FallDetected(analysis));
              _phaseStartMs = s.tMs;
              _go(DetectorState.cooldown, events);
            } else {
              events.add(CandidateRejected(analysis));
              _clearFreeFall();
              _go(DetectorState.idle, events);
            }
          } else if (s.tMs - _phaseStartMs >=
              _config.maxStillnessWaitMs) {
            // Nunca quedó quieto: la persona siguió moviéndose.
            final analysis = _evaluate(_minStdSeen);
            events.add(CandidateRejected(analysis));
            _clearFreeFall();
            _go(DetectorState.idle, events);
          }
        }
      case DetectorState.cooldown:
        if (s.tMs - _phaseStartMs >= _config.cooldownMs) {
          _clearFreeFall();
          _go(DetectorState.idle, events);
        }
    }
    return events;
  }

  void _trackFreeFall(AccelSample s, double g) {
    if (g < _config.freeFallThresholdG) {
      _freeFallStartMs ??= s.tMs;
    } else if (_freeFallStartMs != null) {
      final dur = s.tMs - _freeFallStartMs!;
      if (dur >= _config.minFreeFallMs) {
        _lastFreeFallEndMs = s.tMs;
        _lastFreeFallDurationMs = dur;
      }
      _freeFallStartMs = null;
    }
  }

  void _clearFreeFall() {
    _freeFallStartMs = null;
    _lastFreeFallEndMs = null;
    _lastFreeFallDurationMs = 0;
  }

  /// Vector gravedad promedio en la ventana previa al impacto. Si no hay
  /// suficiente historial, usa las muestras más antiguas disponibles.
  Vec3? _orientationBefore(int impactMs) {
    final from = impactMs - _config.preOrientationFromMs;
    final to = impactMs - _config.preOrientationToMs;
    var window =
        _history.where((e) => e.tMs >= from && e.tMs <= to).toList();
    if (window.isEmpty) {
      window = _history.take(math.max(1, _history.length ~/ 4)).toList();
    }
    if (window.isEmpty) return null;
    return Vec3(mean(window.map((e) => e.x)), mean(window.map((e) => e.y)),
        mean(window.map((e) => e.z)));
  }

  /// [std]: desviación de la ventana evaluada (o la mínima vista si nunca
  /// hubo quietud).
  FallAnalysis _evaluate(double std) {
    final post = Vec3(mean(_stillWindow.map((e) => e.x)),
        mean(_stillWindow.map((e) => e.y)), mean(_stillWindow.map((e) => e.z)));
    final angle = _preOrientation == null ? 0.0 : _preOrientation!.angleToDeg(post);

    String? reason;
    if (std > _config.stillnessMaxStd) {
      reason = 'Siguió en movimiento ${(_config.maxStillnessWaitMs / 1000).toStringAsFixed(0)} s '
          'después del impacto (std mínima ${std.toStringAsFixed(2)} > '
          '${_config.stillnessMaxStd} m/s²)';
    } else if (angle < _config.minOrientationChangeDeg) {
      reason = 'La orientación casi no cambió '
          '(${angle.toStringAsFixed(0)}° < ${_config.minOrientationChangeDeg.toStringAsFixed(0)}°)';
    }
    return FallAnalysis(
      impactTimeMs: _impactMs,
      peakG: _peakG,
      freeFallMs: _impactFreeFallMs,
      orientationChangeDeg: angle,
      postImpactStd: std,
      isFall: reason == null,
      rejectionReason: reason,
    );
  }

  void _go(DetectorState next, List<DetectorEvent> events) {
    if (next == _state) return;
    _state = next;
    events.add(DetectorStateChanged(next));
  }
}
