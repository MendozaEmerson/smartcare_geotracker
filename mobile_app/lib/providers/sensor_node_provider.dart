import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/accel_sample.dart';
import '../models/geo_fix.dart';
import '../models/node_event.dart';
import '../services/events/node_event_sink.dart';
import '../services/fall_detection/fall_detection_config.dart';
import '../services/fall_detection/fall_detector.dart';
import '../services/fall_detection/fall_simulator.dart';
import '../services/sensors/accelerometer_service.dart';
import '../services/sensors/location_service.dart';
import '../services/sensors/sensor_recorder.dart';

/// Orquestador del NODO SENSOR (el "cerebro" del teléfono monitoreado).
///
///   Acelerómetro ──► FallDetector ──► cuenta regresiva ──► NodeEvent ──► sink
///   GPS ───────────► última ubicación ─────────────────────┘
///   Botón SOS ─────────────────────────────────────────────┘
///
/// Expone el estado a la interfaz mediante ChangeNotifier (paquete provider).
class SensorNodeProvider extends ChangeNotifier {
  SensorNodeProvider({
    AccelerometerService? accelerometer,
    LocationService? location,
    NodeEventSink? sink,
    FallDetectionConfig config = const FallDetectionConfig(),
  })  : _accel = accelerometer ?? AccelerometerService(),
        _location = location ?? LocationService(),
        _sink = sink ?? LocalOnlyEventSink(),
        _detector = FallDetector(config: config);

  final AccelerometerService _accel;
  final LocationService _location;
  NodeEventSink _sink;
  final FallDetector _detector;
  final SensorRecorder recorder = SensorRecorder();

  /// Segundos para que la persona cancele antes de enviar la alerta.
  static const int confirmationSeconds = 15;

  /// Intervalo de las actualizaciones periódicas de ubicación.
  static const Duration locationInterval = Duration(seconds: 10);

  // ---------------- Estado público ----------------
  bool _monitoring = false;
  bool get monitoring => _monitoring;

  LocationAccess? _locationAccess;
  LocationAccess? get locationAccess => _locationAccess;

  bool _gpsServiceOn = false;
  bool get gpsServiceOn => _gpsServiceOn;

  GeoFix? _lastFix;
  GeoFix? get lastFix => _lastFix;

  String? _locationError;
  String? get locationError => _locationError;

  AccelSample? _latest;
  AccelSample? get latest => _latest;

  /// Últimas ~6 s de |a| (m/s²) para la gráfica.
  final ListQueue<double> _magHistory = ListQueue();
  List<double> get magHistory => List.unmodifiable(_magHistory);
  static const int magHistoryLength = 300;

  double _measuredHz = 0;
  double get measuredHz => _measuredHz;

  DetectorState get detectorState => _detector.state;
  FallDetectionConfig get config => _detector.config;

  FallAnalysis? _lastAnalysis;
  FallAnalysis? get lastAnalysis => _lastAnalysis;

  /// Cuenta regresiva activa (null si no hay posible caída pendiente).
  int? _countdown;
  int? get countdown => _countdown;
  bool _pendingIsSimulated = false;
  bool get pendingIsSimulated => _pendingIsSimulated;

  SimScenario? _runningScenario;
  SimScenario? get runningScenario => _runningScenario;

  final List<NodeEvent> _events = [];
  List<NodeEvent> get events => List.unmodifiable(_events.reversed);

  String get sinkDescription => _sink.description;
  bool get sinkIsRemote => _sink.isRemote;

  // ---------------- Internos ----------------
  StreamSubscription<AccelSample>? _accelSub;
  StreamSubscription<GeoFix>? _locSub;
  StreamSubscription<bool>? _gpsStatusSub;
  Timer? _simTimer;
  Timer? _countdownTimer;
  Timer? _uiTimer;
  bool _dirty = false;
  int _rateCount = 0;
  int _rateWindowStart = 0;

  /// Permite cambiar el destino de eventos (Fase 5: MQTT).
  void attachSink(NodeEventSink sink) {
    _sink = sink;
    notifyListeners();
  }

  /// Se llama con cada ubicación nueva: `reason` = periodic | tracking |
  /// on_demand | event. Lo usa DeviceLinkProvider para publicarla por MQTT
  /// y evaluar geocercas.
  void Function(GeoFix fix, String reason)? onLocation;

  /// Seguimiento continuo (solicitado por el cuidador): ubicación cada 3 s.
  bool _tracking = false;
  bool get tracking => _tracking;
  static const Duration trackingInterval = Duration(seconds: 3);

  Future<void> setTracking(bool on) async {
    if (on == _tracking) return;
    _tracking = on;
    if (_monitoring) await _restartLocationStream();
    notifyListeners();
  }

  Future<void> _restartLocationStream() async {
    await _locSub?.cancel();
    _locSub = null;
    if (_locationAccess != LocationAccess.granted) return;
    _locSub = _location
        .watch(
          interval: _tracking ? trackingInterval : locationInterval,
          keepAliveInBackground: true,
        )
        .listen(
      (fix) {
        _lastFix = fix;
        _locationError = null;
        onLocation?.call(fix, _tracking ? 'tracking' : 'periodic');
        notifyListeners();
      },
      onError: (Object e) {
        _locationError = e.toString();
        notifyListeners();
      },
    );
  }

  /// Resumen de 1 s del acelerómetro (telemetría ligera, no 50 muestras).
  Map<String, dynamic>? accelSummary() {
    final s = _latest;
    if (s == null || _magHistory.isEmpty) return null;
    final last = _magHistory.toList().reversed.take(50).toList();
    final mean = last.reduce((a, b) => a + b) / last.length;
    var v = 0.0;
    for (final m in last) {
      v += (m - mean) * (m - mean);
    }
    return {
      'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
      'n': last.length,
      'mag_min': double.parse(last.reduce((a, b) => a < b ? a : b).toStringAsFixed(2)),
      'mag_max': double.parse(last.reduce((a, b) => a > b ? a : b).toStringAsFixed(2)),
      'mag_mean': double.parse(mean.toStringAsFixed(2)),
      'mag_std': double.parse((v / last.length).toStringAsFixed(3)),
      'hz': double.parse(_measuredHz.toStringAsFixed(1)),
      'last': s.toJson(),
    };
  }

  /// Agrega un evento generado fuera del detector (p. ej. geocercas).
  void addExternalEvent(NodeEvent e) {
    _addEvent(e);
    notifyListeners();
  }

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    _gpsServiceOn = await _location.isServiceEnabled();
    _gpsStatusSub = _location.serviceEnabledStream().listen((on) {
      _gpsServiceOn = on;
      notifyListeners();
    });
    // La interfaz se redibuja a ~15 Hz aunque lleguen 50 muestras/s.
    _uiTimer = Timer.periodic(const Duration(milliseconds: 66), (_) {
      if (_dirty) {
        _dirty = false;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  // ---------------- Monitoreo real ----------------
  Future<void> setMonitoring(bool on) async {
    if (on == _monitoring) return;
    if (on) {
      _monitoring = true;
      _detector.reset();
      _accelSub = _accel.stream().listen(_onRealSample);
      await requestLocationPermission();
      await _restartLocationStream();
    } else {
      _monitoring = false;
      await _accelSub?.cancel();
      await _locSub?.cancel();
      _accelSub = null;
      _locSub = null;
    }
    notifyListeners();
  }

  Future<void> requestLocationPermission() async {
    _locationAccess = await _location.ensurePermission();
    notifyListeners();
  }

  Future<void> openLocationSettings() async {
    if (_locationAccess == LocationAccess.serviceDisabled) {
      await _location.openLocationSettings();
    } else {
      await _location.openAppSettings();
    }
  }

  /// Solicitud de ubicación bajo demanda (botón o comando `locate` del
  /// cuidador).
  Future<GeoFix?> refreshLocation() async {
    await requestLocationPermission();
    if (_locationAccess != LocationAccess.granted) return null;
    try {
      _lastFix = await _location.getCurrent();
      _locationError = null;
    } catch (e) {
      _locationError = 'No se obtuvo ubicación: $e';
      _lastFix ??= await _location.getLastKnown();
    }
    notifyListeners();
    return _lastFix;
  }

  void _onRealSample(AccelSample s) {
    if (_runningScenario != null) return; // durante simulación se ignora
    _process(s, simulated: false);
  }

  // ---------------- Procesamiento común ----------------
  void _process(AccelSample s, {required bool simulated}) {
    _latest = s;
    _magHistory.addLast(s.magnitude);
    while (_magHistory.length > magHistoryLength) {
      _magHistory.removeFirst();
    }
    recorder.add(s);
    _measureRate(s.tMs);

    for (final ev in _detector.addSample(s)) {
      switch (ev) {
        case DetectorStateChanged():
          break;
        case FallDetected(:final analysis):
          _lastAnalysis = analysis;
          _onFallSuspected(analysis, simulated);
        case CandidateRejected(:final analysis):
          _lastAnalysis = analysis;
          _addEvent(NodeEvent(
            type: NodeEventType.candidateRejected,
            time: DateTime.now(),
            simulated: simulated,
            details: analysis.toJson(),
          ));
      }
    }
    _dirty = true;
  }

  void _measureRate(int tMs) {
    _rateCount++;
    final elapsed = tMs - _rateWindowStart;
    if (elapsed >= 1000) {
      _measuredHz = _rateCount * 1000 / elapsed;
      _rateCount = 0;
      _rateWindowStart = tMs;
    }
  }

  // ---------------- Posible caída → confirmación ----------------
  void _onFallSuspected(FallAnalysis a, bool simulated) {
    if (_countdown != null) return;
    _pendingIsSimulated = simulated;
    _addEvent(NodeEvent(
      type: NodeEventType.fallSuspected,
      time: DateTime.now(),
      location: _lastFix,
      simulated: simulated,
      details: a.toJson(),
    ));
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    _countdown = confirmationSeconds;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      _countdown = _countdown! - 1;
      if (_countdown! % 3 == 0) HapticFeedback.heavyImpact();
      if (_countdown! <= 0) {
        t.cancel();
        _countdown = null;
        _emitFallAlert(a);
      }
      notifyListeners();
    });
    notifyListeners();
  }

  /// La persona pulsa "Estoy bien".
  void cancelPendingAlert() {
    if (_countdown == null) return;
    _countdownTimer?.cancel();
    _countdown = null;
    _addEvent(NodeEvent(
      type: NodeEventType.fallCancelled,
      time: DateTime.now(),
      simulated: _pendingIsSimulated,
      details: _lastAnalysis?.toJson() ?? const {},
    ));
    notifyListeners();
  }

  /// La persona pulsa "Necesito ayuda" durante la cuenta regresiva.
  Future<void> confirmPendingAlertNow() async {
    if (_countdown == null) return;
    _countdownTimer?.cancel();
    _countdown = null;
    await _emitFallAlert(_lastAnalysis);
    notifyListeners();
  }

  Future<void> _emitFallAlert(FallAnalysis? a) async {
    final fix = await _freshLocationOrLast();
    final e = NodeEvent(
      type: NodeEventType.fallAlert,
      time: DateTime.now(),
      location: fix,
      simulated: _pendingIsSimulated,
      details: a?.toJson() ?? const {},
    );
    _addEvent(e);
    notifyListeners();
  }

  // ---------------- SOS ----------------
  Future<NodeEvent> triggerSos() async {
    HapticFeedback.heavyImpact();
    final fix = await _freshLocationOrLast();
    final e = NodeEvent(
      type: NodeEventType.sos,
      time: DateTime.now(),
      location: fix,
      details: const {'trigger': 'button'},
    );
    _addEvent(e);
    notifyListeners();
    return e;
  }

  /// Para una emergencia se intenta una ubicación nueva durante 8 s; si no
  /// llega, se usa la última conocida (mejor una ubicación algo vieja que
  /// ninguna).
  Future<GeoFix?> _freshLocationOrLast() async {
    if (_locationAccess != LocationAccess.granted) {
      await requestLocationPermission();
    }
    if (_locationAccess == LocationAccess.granted) {
      try {
        _lastFix = await _location.getCurrent(timeout: const Duration(seconds: 8));
      } catch (_) {
        _lastFix ??= await _location.getLastKnown();
      }
    }
    return _lastFix;
  }

  // ---------------- Modo de prueba ----------------
  /// Reproduce un escenario sintético EN TIEMPO REAL a través del MISMO
  /// detector que usan los datos reales.
  void runScenario(SimScenario scenario) {
    stopScenario();
    _detector.reset();
    final samples = FallSimulator().generate(scenario, startMs: _accel.nowMs());
    final queue = Queue<AccelSample>.of(samples);
    _runningScenario = scenario;
    _simTimer = Timer.periodic(const Duration(milliseconds: 20), (t) {
      if (queue.isEmpty) {
        stopScenario();
        return;
      }
      _process(queue.removeFirst(), simulated: true);
    });
    notifyListeners();
  }

  void stopScenario() {
    _simTimer?.cancel();
    _simTimer = null;
    if (_runningScenario != null) {
      _runningScenario = null;
      _detector.reset();
      notifyListeners();
    }
  }

  // ---------------- Configuración y grabación ----------------
  void updateConfig(FallDetectionConfig c) {
    _detector.config = c;
    notifyListeners();
  }

  void startRecording(String label) {
    recorder.start(label);
    notifyListeners();
  }

  Future<String> stopRecording() async {
    final path = await recorder.stopAndSave();
    notifyListeners();
    return path;
  }

  void clearEvents() {
    _events.clear();
    notifyListeners();
  }

  /// Registra el evento y, si corresponde, lo envía al destino (MQTT).
  void _addEvent(NodeEvent e) {
    if (e.type.isTransmitted) _sink.publish(e);
    _events.add(e);
    if (_events.length > 200) _events.removeAt(0);
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _locSub?.cancel();
    _gpsStatusSub?.cancel();
    _simTimer?.cancel();
    _countdownTimer?.cancel();
    _uiTimer?.cancel();
    super.dispose();
  }
}
