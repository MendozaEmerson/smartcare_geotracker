import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart' show MqttQos;
import 'package:uuid/uuid.dart';

import '../core/config/app_config.dart';
import '../models/device_status.dart';
import '../models/geo_fix.dart';
import '../models/geofence.dart';
import '../models/node_event.dart';
import '../services/cloud/firebase_services.dart';
import '../services/events/mqtt_event_sink.dart';
import '../services/geofence/geofence_evaluator.dart';
import '../services/mqtt/mqtt_service.dart';
import '../services/mqtt/topics.dart';
import '../services/storage/settings_store.dart';
import 'sensor_node_provider.dart';
import 'session_provider.dart';

/// Solicitud de vínculo recibida de un cuidador (pendiente de aceptar).
class PairRequest {
  final String caregiverId;
  final String caregiverName;
  final String code;
  const PairRequest(this.caregiverId, this.caregiverName, this.code);
}

/// Conecta el NODO SENSOR (teléfono de la persona monitoreada) con el broker
/// MQTT. Es la pieza IoT del lado del dispositivo:
///
///  - publica `status` (retenido, con Last Will `online:false`),
///  - publica la ubicación periódica / en seguimiento / bajo demanda,
///  - publica el resumen del acelerómetro (1 Hz) durante el seguimiento,
///  - envía los eventos (SOS, caída, geocercas) mediante [MqttEventSink],
///  - recibe comandos del cuidador (`locate`, `track_start`, `track_stop`,
///    `ping`, `alert_ack`) y SOLO los acepta de cuidadores autorizados,
///  - recibe las geocercas y las evalúa localmente,
///  - gestiona el vínculo con consentimiento (código de 6 dígitos).
class DeviceLinkProvider extends ChangeNotifier {
  DeviceLinkProvider({
    required this.store,
    required this.cloud,
    required this.node,
    required this.session,
  });

  final SettingsStore store;
  final FirebaseServices cloud;
  final SensorNodeProvider node;
  final SessionProvider session;

  static const Duration periodicPublishEvery = Duration(seconds: 30);
  static const Duration pairingValidity = Duration(minutes: 10);

  String _deviceId = '';
  String get deviceId => _deviceId;

  BrokerConfig _broker = BrokerConfig.publicTestBroker;
  BrokerConfig get broker => _broker;

  MqttService? _mqtt;
  MqttEventSink? _sink;
  MqttLinkState _linkState = MqttLinkState.disconnected;
  MqttLinkState get linkState => _linkState;
  String? get lastError => _mqtt?.lastError;
  int get pendingEvents => _sink?.pendingCount ?? 0;

  String _network = 'desconocida';
  String get network => _network;
  bool get hasNetwork => _network != 'sin conexión';

  final Map<String, String> _caregivers = {};
  Map<String, String> get caregivers => Map.unmodifiable(_caregivers);

  final GeofenceEvaluator _evaluator = GeofenceEvaluator();
  List<Geofence> get geofences => _evaluator.fences;
  bool? insideOf(String id) => _evaluator.isInside(id);

  String? _pairingCode;
  String? get pairingCode => _pairingCode;
  DateTime? _pairingExpires;
  DateTime? get pairingExpires => _pairingExpires;
  PairRequest? _pendingRequest;
  PairRequest? get pendingRequest => _pendingRequest;

  /// Aviso visible para la persona: "Tu familiar vio tu alerta".
  String? _notice;
  String? get notice => _notice;
  void clearNotice() {
    _notice = null;
    notifyListeners();
  }

  DateTime? _lastPeriodicPublish;
  DateTime? _lastLocationPublish;
  DateTime? get lastLocationPublish => _lastLocationPublish;
  final Set<String> _seenCmds = {};
  Timer? _statusTimer;
  Timer? _accelTimer;
  Timer? _pairingTimer;
  StreamSubscription<MqttLinkState>? _stateSub;
  StreamSubscription<List<ConnectivityResult>>? _netSub;
  bool _lastMonitoring = false;
  bool _lastGps = false;
  bool _lastTracking = false;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _deviceId = store.getString('device.id') ?? '';
    if (_deviceId.isEmpty) {
      _deviceId = const Uuid().v4();
      await store.setString('device.id', _deviceId);
    }
    final saved = store.getJson('device.caregivers');
    if (saved is Map) {
      _caregivers.addAll(saved.map((k, v) => MapEntry(k as String, v as String)));
    }
    final fences = store.getJson('device.geofences');
    if (fences is List) {
      _evaluator.setGeofences(
          fences.whereType<Map<String, dynamic>>().map(Geofence.fromJson).toList());
    }
    _broker = await store.loadBroker();

    final conn = Connectivity();
    _network = _describe(await conn.checkConnectivity());
    _netSub = conn.onConnectivityChanged.listen((r) {
      _network = _describe(r);
      _publishStatus();
      notifyListeners();
    });

    node.onLocation = _onLocation;
    node.addListener(_onNodeChanged);
    if (cloud.enabled && session.consent != null) {
      unawaited(cloud
          .upsertDevice(
              deviceId: _deviceId,
              displayName: session.displayName,
              consent: session.consent!)
          .catchError((_) {}));
    }
    await connect();
    _statusTimer = Timer.periodic(const Duration(seconds: 60), (_) => _publishStatus());
  }

  String _describe(List<ConnectivityResult> r) {
    if (r.contains(ConnectivityResult.wifi)) return 'Wi-Fi';
    if (r.contains(ConnectivityResult.mobile)) return 'datos móviles';
    if (r.contains(ConnectivityResult.ethernet)) return 'ethernet';
    if (r.isEmpty || r.every((e) => e == ConnectivityResult.none)) return 'sin conexión';
    return 'otra';
  }

  // ---------------- Conexión MQTT ----------------
  Future<void> connect() async {
    await _stateSub?.cancel();
    await _mqtt?.dispose();
    final rnd = math.Random().nextInt(0xFFFFFF).toRadixString(16);
    final m = MqttService(
      config: _broker,
      clientId: 'sc-node-${_deviceId.substring(0, 8)}-$rnd',
    );
    _mqtt = m;
    _stateSub = m.stateStream.listen((s) {
      _linkState = s;
      notifyListeners();
    });
    m.onConnected = _onConnected;
    m.subscribe(Topics.cmd(_deviceId), _onCmd);
    m.subscribe(Topics.geofences(_deviceId), _onGeofences);
    if (_pairingCode != null) {
      m.subscribe(Topics.pairRequest(_pairingCode!), _onPairRequest);
    }
    _sink = MqttEventSink(mqtt: m, deviceId: _deviceId, cloud: cloud);
    node.attachSink(_sink!);
    await m.connect(
      willTopic: Topics.status(_deviceId),
      willPayload: const DeviceStatus(online: false).toJson(),
    );
    notifyListeners();
  }

  void _onConnected() {
    _publishStatus();
    _sink?.flush();
    final fix = node.lastFix;
    if (fix != null) _publishLocation(fix, 'reconnect');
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

  void _publishStatus() {
    _mqtt?.publishJson(
      Topics.status(_deviceId),
      DeviceStatus(
        online: true,
        ts: DateTime.now(),
        gps: node.gpsServiceOn,
        monitoring: node.monitoring,
        network: _network,
        tracking: node.tracking,
      ).toJson(),
      retain: true,
    );
  }

  void _onNodeChanged() {
    if (node.monitoring != _lastMonitoring ||
        node.gpsServiceOn != _lastGps ||
        node.tracking != _lastTracking) {
      _lastMonitoring = node.monitoring;
      _lastGps = node.gpsServiceOn;
      _lastTracking = node.tracking;
      _publishStatus();
    }
  }

  // ---------------- Ubicación y geocercas ----------------
  void _onLocation(GeoFix fix, String reason) {
    final now = DateTime.now();
    final periodicDue = _lastPeriodicPublish == null ||
        now.difference(_lastPeriodicPublish!) >= periodicPublishEvery;
    if (reason != 'periodic' || periodicDue) {
      if (reason == 'periodic') _lastPeriodicPublish = now;
      _publishLocation(fix, reason);
    }
    for (final t in _evaluator.evaluate(fix)) {
      node.addExternalEvent(NodeEvent(
        type: t.exited ? NodeEventType.geofenceExit : NodeEventType.geofenceEnter,
        time: now,
        location: fix,
        details: {
          'geofenceId': t.geofence.id,
          'geofenceName': t.geofence.name,
          'distance_m': t.distanceM.round(),
          'radius_m': t.geofence.radiusM.round(),
        },
      ));
    }
    notifyListeners();
  }

  void _publishLocation(GeoFix fix, String reason) {
    final ok = _mqtt?.publishJson(
          Topics.location(_deviceId),
          {...fix.toJson(), 'reason': reason},
          retain: true,
        ) ??
        false;
    if (ok) _lastLocationPublish = DateTime.now();
  }

  void _onGeofences(String topic, Map<String, dynamic> j) {
    final list = (j['geofences'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map(Geofence.fromJson)
            .toList() ??
        const <Geofence>[];
    _evaluator.setGeofences(list);
    store.setJson('device.geofences', list.map((g) => g.toJson()).toList());
    final fix = node.lastFix;
    if (fix != null) _onLocation(fix, 'event');
    notifyListeners();
  }

  // ---------------- Comandos del cuidador ----------------
  Future<void> _onCmd(String topic, Map<String, dynamic> j) async {
    final cmdId = j['cmdId'] as String?;
    final type = j['type'] as String?;
    final from = j['from'] as String?;
    if (cmdId == null || type == null) return;
    if (!_seenCmds.add(cmdId)) return; // duplicado (QoS 1)
    final t0 = DateTime.now();

    void ack(bool ok, [Map<String, dynamic> extra = const {}]) {
      _mqtt?.publishJson(Topics.cmdAck(_deviceId), {
        'cmdId': cmdId,
        'type': type,
        'ok': ok,
        'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
        'latency_ms': DateTime.now().difference(t0).inMilliseconds,
        ...extra,
      });
    }

    // Autorización: solo cuidadores vinculados con consentimiento.
    if (from == null || !_caregivers.containsKey(from)) {
      ack(false, {'error': 'unauthorized'});
      return;
    }
    switch (type) {
      case 'locate':
        final fix = await node.refreshLocation();
        if (fix != null) _publishLocation(fix, 'on_demand');
        ack(fix != null, fix == null ? {'error': 'no_location'} : const {});
      case 'track_start':
        await node.setTracking(true);
        _accelTimer?.cancel();
        _accelTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          final s = node.accelSummary();
          if (s != null) _mqtt?.publishJson(Topics.accel(_deviceId), s, qos: MqttQos.atMostOnce);
        });
        ack(true, {'monitoring': node.monitoring});
      case 'track_stop':
        await node.setTracking(false);
        _accelTimer?.cancel();
        ack(true);
      case 'ping':
        ack(true);
      case 'alert_ack':
        _notice = '${_caregivers[from]} vio tu alerta y está en camino.';
        ack(true);
        notifyListeners();
      default:
        ack(false, {'error': 'unknown_command'});
    }
  }

  // ---------------- Vínculo con consentimiento ----------------
  /// Genera un código de 6 dígitos válido 10 minutos.
  void startPairing() {
    stopPairing();
    final code = (100000 + math.Random.secure().nextInt(900000)).toString();
    _pairingCode = code;
    _pairingExpires = DateTime.now().add(pairingValidity);
    _mqtt?.subscribe(Topics.pairRequest(code), _onPairRequest);
    _pairingTimer = Timer(pairingValidity, stopPairing);
    notifyListeners();
  }

  void stopPairing() {
    _pairingTimer?.cancel();
    if (_pairingCode != null) _mqtt?.unsubscribe(Topics.pairRequest(_pairingCode!));
    _pairingCode = null;
    _pairingExpires = null;
    notifyListeners();
  }

  void _onPairRequest(String topic, Map<String, dynamic> j) {
    final id = j['caregiverId'] as String?;
    if (id == null || _pairingCode == null) return;
    _pendingRequest = PairRequest(id, j['name'] as String? ?? 'Cuidador', _pairingCode!);
    notifyListeners();
  }

  /// La persona acepta o rechaza al cuidador (consentimiento explícito).
  Future<void> respondPairing(bool accept) async {
    final r = _pendingRequest;
    if (r == null) return;
    _pendingRequest = null;
    _mqtt?.publishJson(Topics.pairResponse(r.code), {
      'accepted': accept,
      'caregiverId': r.caregiverId,
      if (accept) 'deviceId': _deviceId,
      if (accept) 'deviceName': session.displayName,
      'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
    });
    if (accept) {
      _caregivers[r.caregiverId] = r.caregiverName;
      await store.setJson('device.caregivers', _caregivers);
      unawaited(cloud.addCaregiver(_deviceId, r.caregiverId).catchError((_) {}));
      stopPairing();
    }
    notifyListeners();
  }

  Future<void> removeCaregiver(String id) async {
    _caregivers.remove(id);
    await store.setJson('device.caregivers', _caregivers);
    unawaited(cloud.removeCaregiver(_deviceId, id).catchError((_) {}));
    notifyListeners();
  }

  /// Al revocar el consentimiento: se desvinculan todos y se borra la última
  /// ubicación retenida del broker.
  Future<void> revokeAll() async {
    for (final id in _caregivers.keys.toList()) {
      await removeCaregiver(id);
    }
    _mqtt?.clearRetained(Topics.location(_deviceId));
    await node.setMonitoring(false);
  }

  Future<void> stop() async {
    _started = false;
    node.removeListener(_onNodeChanged);
    node.onLocation = null;
    _statusTimer?.cancel();
    _accelTimer?.cancel();
    _pairingTimer?.cancel();
    await _netSub?.cancel();
    await _stateSub?.cancel();
    _mqtt?.publishJson(Topics.status(_deviceId), const DeviceStatus(online: false).toJson(),
        retain: true);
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

