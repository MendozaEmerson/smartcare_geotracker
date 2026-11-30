import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:uuid/uuid.dart';

import '../core/config/app_config.dart';
import '../models/device_status.dart';
import '../models/geo_fix.dart';
import '../models/geofence.dart';
import '../models/node_event.dart';
import '../services/cloud/firebase_services.dart';
import '../services/mqtt/mqtt_service.dart';
import '../services/mqtt/topics.dart';
import '../services/storage/settings_store.dart';
import 'session_provider.dart';

/// Dispositivo vinculado al cuidador.
class LinkedDevice {
  final String id;
  final String name;
  const LinkedDevice(this.id, this.name);
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// Medición de tiempos para el plan de pruebas (Fase 8).
class LatencySample {
  /// `cmd_rtt`: ida y vuelta de un comando (cuidador → nodo → cuidador).
  /// `locate_total`: desde que se pide la ubicación hasta que llega.
  /// `event_delay`: hora de recepción − hora del evento en el nodo (depende
  /// de que los relojes de ambos teléfonos estén sincronizados).
  final String kind;
  final int ms;
  final DateTime at;
  const LatencySample(this.kind, this.ms, this.at);

  Map<String, dynamic> toJson() => {'kind': kind, 'ms': ms, 'at': at.toIso8601String()};
  factory LatencySample.fromJson(Map<String, dynamic> j) => LatencySample(
      j['kind'] as String, (j['ms'] as num).toInt(), DateTime.parse(j['at'] as String));
}

/// Lado del CUIDADOR: se suscribe a los tópicos del dispositivo vinculado,
/// muestra ubicación/alertas/estado y envía comandos.
class CaregiverProvider extends ChangeNotifier {
  CaregiverProvider({required this.store, required this.cloud, required this.session});

  final SettingsStore store;
  final FirebaseServices cloud;
  final SessionProvider session;
  final AudioPlayer _player = AudioPlayer();

  MqttService? _mqtt;
  StreamSubscription<MqttLinkState>? _stateSub;
  MqttLinkState _linkState = MqttLinkState.disconnected;
  MqttLinkState get linkState => _linkState;
  String? get lastError => _mqtt?.lastError;

  BrokerConfig _broker = BrokerConfig.publicTestBroker;
  BrokerConfig get broker => _broker;

  String _network = 'desconocida';
  String get network => _network;
  StreamSubscription<List<ConnectivityResult>>? _netSub;

  LinkedDevice? _device;
  LinkedDevice? get device => _device;

  DeviceStatus _status = DeviceStatus.unknown;
  DeviceStatus get status => _status;

  GeoFix? _lastFix;
  GeoFix? get lastFix => _lastFix;
  DateTime? _lastFixReceivedAt;
  DateTime? get lastFixReceivedAt => _lastFixReceivedAt;
  String? _lastFixReason;
  String? get lastFixReason => _lastFixReason;

  final List<GeoFix> _track = [];
  List<GeoFix> get track => List.unmodifiable(_track);

  Map<String, dynamic>? _accel;
  Map<String, dynamic>? get accel => _accel;

  final List<NodeEvent> _events = [];
  List<NodeEvent> get events => List.unmodifiable(_events);
  final Set<String> _seenEvents = {};

  NodeEvent? _activeAlarm;
  NodeEvent? get activeAlarm => _activeAlarm;

  List<Geofence> _geofences = [];
  List<Geofence> get geofences => List.unmodifiable(_geofences);

  bool _trackingRequested = false;
  bool get trackingRequested => _trackingRequested;

  final Map<String, (String type, DateTime sentAt)> _pendingCmds = {};
  DateTime? _locateSentAt;
  bool get waitingLocation => _locateSentAt != null;
  String? _lastCmdResult;
  String? get lastCmdResult => _lastCmdResult;

  final List<LatencySample> _latencies = [];
  List<LatencySample> get latencies => List.unmodifiable(_latencies);

  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    final d = store.getJson('cg.device');
    if (d is Map) _device = LinkedDevice(d['id'] as String, d['name'] as String);
    final ev = store.getJson('cg.events');
    if (ev is List) {
      for (final e in ev.whereType<Map<String, dynamic>>()) {
        final p = NodeEvent.tryParse(e);
        if (p != null && _seenEvents.add(p.eventId)) _events.add(p);
      }
    }
    final gf = store.getJson('cg.geofences');
    if (gf is List) {
      _geofences = gf.whereType<Map<String, dynamic>>().map(Geofence.fromJson).toList();
    }
    final lat = store.getJson('cg.latencies');
    if (lat is List) {
      _latencies.addAll(lat.whereType<Map<String, dynamic>>().map(LatencySample.fromJson));
    }
    _broker = await store.loadBroker();
    final conn = Connectivity();
    _network = _describe(await conn.checkConnectivity());
    _netSub = conn.onConnectivityChanged.listen((r) {
      _network = _describe(r);
      notifyListeners();
    });
    await connect();
    if (_device != null) unawaited(_mergeCloudHistory());
  }

  String _describe(List<ConnectivityResult> r) {
    if (r.contains(ConnectivityResult.wifi)) return 'Wi-Fi';
    if (r.contains(ConnectivityResult.mobile)) return 'datos móviles';
    if (r.isEmpty || r.every((e) => e == ConnectivityResult.none)) return 'sin conexión';
    return 'otra';
  }

  Future<void> connect() async {
    await _stateSub?.cancel();
    await _mqtt?.dispose();
    final rnd = math.Random().nextInt(0xFFFFFF).toRadixString(16);
    final idPart = session.userId.length >= 8 ? session.userId.substring(0, 8) : 'anon';
    final m = MqttService(config: _broker, clientId: 'sc-cg-$idPart-$rnd');
    _mqtt = m;
    _stateSub = m.stateStream.listen((s) {
      _linkState = s;
      notifyListeners();
    });
    if (_device != null) _subscribeDevice(_device!.id);
    await m.connect();
    notifyListeners();
  }

  Future<void> saveBroker(BrokerConfig c) async {
    _broker = c;
    await store.saveBroker(c);
    await connect();
  }

  Future<void> resetBroker() async {
    await store.resetBroker();
    _broker = await store.loadBroker();
    await connect();
  }

  void _subscribeDevice(String id) {
    final m = _mqtt!;
    m.subscribe(Topics.status(id), (_, j) {
      _status = DeviceStatus.fromJson(j);
      notifyListeners();
    });
    m.subscribe(Topics.location(id), _onLocation);
    m.subscribe(Topics.events(id), _onEvent);
    m.subscribe(Topics.cmdAck(id), _onAck);
    m.subscribe(Topics.accel(id), (_, j) {
      _accel = j;
      notifyListeners();
    });
    m.subscribe(Topics.geofences(id), (_, j) {
      final list = (j['geofences'] as List?)
          ?.whereType<Map<String, dynamic>>()
          .map(Geofence.fromJson)
          .toList();
      if (list != null) {
        _geofences = list;
        store.setJson('cg.geofences', list.map((g) => g.toJson()).toList());
        notifyListeners();
      }
    });
  }

  void _unsubscribeDevice(String id) {
    for (final t in [
      Topics.status(id),
      Topics.location(id),
      Topics.events(id),
      Topics.cmdAck(id),
      Topics.accel(id),
      Topics.geofences(id),
    ]) {
      _mqtt?.unsubscribe(t);
    }
  }

  // ---------------- Vínculo ----------------
  /// Envía la solicitud con el código que muestra el teléfono de la persona.
  /// Devuelve null si fue aceptada o un mensaje de error.
  Future<String?> pair(String code) async {
    final m = _mqtt;
    if (m == null || !m.isConnected) return 'Sin conexión con el broker MQTT.';
    final completer = Completer<String?>();
    m.subscribe(Topics.pairResponse(code), (_, j) async {
      if (j['caregiverId'] != session.userId || completer.isCompleted) return;
      if (j['accepted'] == true && j['deviceId'] is String) {
        _device = LinkedDevice(j['deviceId'] as String, j['deviceName'] as String? ?? 'Persona');
        await store.setJson('cg.device', _device!.toJson());
        _subscribeDevice(_device!.id);
        completer.complete(null);
      } else {
        completer.complete('La persona rechazó la solicitud.');
      }
    });
    m.publishJson(Topics.pairRequest(code), {
      'caregiverId': session.userId,
      'name': session.displayName,
      'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
    });
    final r = await completer.future.timeout(const Duration(seconds: 90),
        onTimeout: () => 'Sin respuesta. Verifica el código y que el otro teléfono '
            'tenga la app abierta y conectada.');
    m.unsubscribe(Topics.pairResponse(code));
    notifyListeners();
    return r;
  }

  Future<void> unlink() async {
    if (_device != null) _unsubscribeDevice(_device!.id);
    _device = null;
    _status = DeviceStatus.unknown;
    _lastFix = null;
    _track.clear();
    await store.remove('cg.device');
    notifyListeners();
  }

  // ---------------- Mensajes recibidos ----------------
  void _onLocation(String topic, Map<String, dynamic> j) {
    try {
      final fix = GeoFix.fromJson(j);
      _lastFix = fix;
      _lastFixReceivedAt = DateTime.now();
      _lastFixReason = j['reason'] as String?;
      _track.add(fix);
      if (_track.length > 300) _track.removeAt(0);
      if (_locateSentAt != null && _lastFixReason == 'on_demand') {
        _addLatency('locate_total', DateTime.now().difference(_locateSentAt!).inMilliseconds);
        _locateSentAt = null;
        _lastCmdResult = 'Ubicación actual recibida.';
      }
      notifyListeners();
    } catch (_) {}
  }

  void _onEvent(String topic, Map<String, dynamic> j) {
    final e = NodeEvent.tryParse(j);
    if (e == null || !_seenEvents.add(e.eventId)) return;
    _addLatency('event_delay', DateTime.now().difference(e.time).inMilliseconds);
    _events.insert(0, e);
    if (_events.length > 200) _events.removeLast();
    _saveEvents();
    if (e.location != null) _lastFix ??= e.location;
    if (e.type.isEmergency) _raiseAlarm(e);
    notifyListeners();
  }

  void _onAck(String topic, Map<String, dynamic> j) {
    final id = j['cmdId'] as String?;
    final pending = id == null ? null : _pendingCmds.remove(id);
    if (pending == null) return;
    final rtt = DateTime.now().difference(pending.$2).inMilliseconds;
    _addLatency('cmd_rtt', rtt);
    final ok = j['ok'] == true;
    _lastCmdResult = ok
        ? 'El dispositivo respondió a "${pending.$1}" en $rtt ms.'
        : 'El dispositivo rechazó "${pending.$1}": ${j['error'] ?? 'error'}';
    if (!ok && pending.$1 == 'locate') _locateSentAt = null;
    notifyListeners();
  }

  // ---------------- Alarma ----------------
  void _raiseAlarm(NodeEvent e) {
    _activeAlarm = e;
    HapticFeedback.heavyImpact();
    // Real: sirena en bucle hasta pulsar "Atendido". Prueba: aviso corto.
    _player.setReleaseMode(e.simulated ? ReleaseMode.stop : ReleaseMode.loop);
    _player.play(AssetSource(e.simulated ? 'sounds/notify.wav' : 'sounds/alarm.wav'),
        volume: 1.0);
  }

  /// El cuidador confirma que vio la alerta: se apaga el sonido y se avisa
  /// a la persona ("Tu familiar vio tu alerta").
  void acknowledgeAlarm() {
    final e = _activeAlarm;
    _player.stop();
    _activeAlarm = null;
    if (e != null) _sendCmd('alert_ack', {'eventId': e.eventId});
    notifyListeners();
  }

  // ---------------- Comandos ----------------
  bool _sendCmd(String type, [Map<String, dynamic> extra = const {}]) {
    final d = _device;
    if (d == null) return false;
    final id = const Uuid().v4();
    final ok = _mqtt?.publishJson(Topics.cmd(d.id), {
          'cmdId': id,
          'type': type,
          'from': session.userId,
          'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
          ...extra,
        }) ??
        false;
    if (ok) {
      _pendingCmds[id] = (type, DateTime.now());
      Timer(const Duration(seconds: 30), () {
        if (_pendingCmds.remove(id) != null) {
          _lastCmdResult = 'El dispositivo no respondió a "$type" (¿desconectado?).';
          if (type == 'locate') _locateSentAt = null;
          notifyListeners();
        }
      });
    } else {
      _lastCmdResult = 'No se pudo enviar: sin conexión con el broker.';
    }
    notifyListeners();
    return ok;
  }

  void requestLocation() {
    if (_sendCmd('locate')) {
      _locateSentAt = DateTime.now();
      _lastCmdResult = 'Solicitando ubicación actual…';
      notifyListeners();
    }
  }

  void setTracking(bool on) {
    if (_sendCmd(on ? 'track_start' : 'track_stop')) {
      _trackingRequested = on;
      notifyListeners();
    }
  }

  void ping() => _sendCmd('ping');

  // ---------------- Geocercas ----------------
  Future<void> upsertGeofence(Geofence g) async {
    _geofences = [..._geofences.where((x) => x.id != g.id), g];
    await _publishGeofences();
  }

  Future<void> deleteGeofence(String id) async {
    _geofences = _geofences.where((x) => x.id != id).toList();
    await _publishGeofences();
  }

  Future<void> _publishGeofences() async {
    await store.setJson('cg.geofences', _geofences.map((g) => g.toJson()).toList());
    final d = _device;
    if (d != null) {
      _mqtt?.publishJson(
        Topics.geofences(d.id),
        {
          'version': DateTime.now().millisecondsSinceEpoch,
          'updatedBy': session.userId,
          'geofences': _geofences.map((g) => g.toJson()).toList(),
        },
        retain: true,
      );
      unawaited(cloud.saveGeofences(d.id, _geofences).catchError((_) {}));
    }
    notifyListeners();
  }

  // ---------------- Historial y mediciones ----------------
  Future<void> _mergeCloudHistory() async {
    try {
      final remote = await cloud.loadEvents(_device!.id);
      for (final e in remote) {
        if (_seenEvents.add(e.eventId)) _events.add(e);
      }
      _events.sort((a, b) => b.time.compareTo(a.time));
      notifyListeners();
    } catch (_) {}
  }

  void _saveEvents() =>
      store.setJson('cg.events', _events.take(200).map((e) => e.toJson()).toList());

  Future<void> clearHistory() async {
    _events.clear();
    _seenEvents.clear();
    await store.remove('cg.events');
    notifyListeners();
  }

  void _addLatency(String kind, int ms) {
    _latencies.add(LatencySample(kind, ms, DateTime.now()));
    if (_latencies.length > 500) _latencies.removeAt(0);
    store.setJson('cg.latencies', _latencies.map((l) => l.toJson()).toList());
  }

  Future<void> clearLatencies() async {
    _latencies.clear();
    await store.remove('cg.latencies');
    notifyListeners();
  }

  /// Estadísticas (n, media, mín, máx) por tipo de medición.
  Map<String, ({int n, double mean, int min, int max})> latencyStats() {
    final out = <String, ({int n, double mean, int min, int max})>{};
    for (final k in ['cmd_rtt', 'locate_total', 'event_delay']) {
      final v = _latencies.where((l) => l.kind == k).map((l) => l.ms).toList();
      if (v.isEmpty) continue;
      out[k] = (
        n: v.length,
        mean: v.reduce((a, b) => a + b) / v.length,
        min: v.reduce(math.min),
        max: v.reduce(math.max),
      );
    }
    return out;
  }

  String latenciesCsv() => [
        'tipo,ms,fecha_hora',
        ..._latencies.map((l) => '${l.kind},${l.ms},${l.at.toIso8601String()}'),
      ].join('\n');

  Future<void> stop() async {
    _started = false;
    _player.stop();
    await _netSub?.cancel();
    await _stateSub?.cancel();
    await _mqtt?.dispose();
    _mqtt = null;
    _linkState = MqttLinkState.disconnected;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
