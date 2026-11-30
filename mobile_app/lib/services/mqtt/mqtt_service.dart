import 'dart:async';
import 'dart:convert';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../../core/config/app_config.dart';

/// Estado de la conexión con el broker.
enum MqttLinkState { disconnected, connecting, connected, error }

typedef JsonHandler = void Function(String topic, Map<String, dynamic> json);

/// Cliente MQTT del sistema (Dart puro: se usa en la app y en las pruebas de
/// consola de `tool/mqtt_smoke_test.dart`).
///
/// Qué hace:
///  - Conecta al broker (TLS + usuario/contraseña si están configurados).
///  - Registra un *Last Will* opcional (mensaje que el broker publica solo si
///    la conexión se cae sin despedirse).
///  - Reconecta automáticamente y vuelve a suscribirse.
///  - Publica y recibe JSON (UTF-8).
class MqttService {
  MqttService({required this.config, required this.clientId});

  BrokerConfig config;
  final String clientId;

  MqttServerClient? _client;
  final Map<String, JsonHandler> _handlers = {};
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updatesSub;

  final _stateCtrl = StreamController<MqttLinkState>.broadcast();
  Stream<MqttLinkState> get stateStream => _stateCtrl.stream;
  MqttLinkState _state = MqttLinkState.disconnected;
  MqttLinkState get state => _state;
  bool get isConnected => _state == MqttLinkState.connected;

  String? _lastError;
  String? get lastError => _lastError;

  /// Se invoca tras cada conexión o reconexión (para re-publicar el estado).
  void Function()? onConnected;

  void _setState(MqttLinkState s) {
    _state = s;
    if (!_stateCtrl.isClosed) _stateCtrl.add(s);
  }

  /// Conecta. [willTopic]/[willPayload]: Last Will retenido (opcional).
  Future<bool> connect({String? willTopic, Map<String, dynamic>? willPayload}) async {
    await disconnect();
    _setState(MqttLinkState.connecting);
    final c = MqttServerClient.withPort(config.host, clientId, config.port)
      ..secure = config.useTls
      ..keepAlivePeriod = 30
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      ..connectTimeoutPeriod = 4000
      ..logging(on: false)
      ..setProtocolV311();

    var msg = MqttConnectMessage().withClientIdentifier(clientId).startClean();
    if (config.username.isNotEmpty) {
      msg = msg.authenticateAs(config.username, config.password);
    }
    if (willTopic != null && willPayload != null) {
      msg = msg
          .withWillTopic(willTopic)
          .withWillMessage(jsonEncode(willPayload))
          .withWillQos(MqttQos.atLeastOnce)
          .withWillRetain();
    }
    c.connectionMessage = msg;
    c.onConnected = () {
      _setState(MqttLinkState.connected);
      onConnected?.call();
    };
    c.onAutoReconnect = () => _setState(MqttLinkState.connecting);
    c.onAutoReconnected = () {
      _setState(MqttLinkState.connected);
      onConnected?.call();
    };
    c.onDisconnected = () => _setState(MqttLinkState.disconnected);
    _client = c;

    try {
      await c.connect();
    } catch (e) {
      _lastError = e.toString();
      c.disconnect();
      _client = null;
      _setState(MqttLinkState.error);
      return false;
    }
    if (c.connectionStatus?.state != MqttConnectionState.connected) {
      _lastError = 'Rechazado por el broker: ${c.connectionStatus?.returnCode}';
      _client = null;
      _setState(MqttLinkState.error);
      return false;
    }
    _lastError = null;
    _updatesSub = c.updates?.listen(_onMessages);
    for (final t in _handlers.keys) {
      c.subscribe(t, MqttQos.atLeastOnce);
    }
    _setState(MqttLinkState.connected);
    return true;
  }

  void _onMessages(List<MqttReceivedMessage<MqttMessage>> msgs) {
    for (final m in msgs) {
      final handler = _handlers[m.topic];
      final pub = m.payload;
      if (handler == null || pub is! MqttPublishMessage) continue;
      final bytes = pub.payload.message;
      if (bytes.isEmpty) continue; // retenido borrado
      try {
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is Map<String, dynamic>) handler(m.topic, decoded);
      } catch (_) {
        // Mensaje no JSON: se ignora (no rompe el cliente).
      }
    }
  }

  /// Suscribe a un tópico exacto. Se mantiene tras reconexiones.
  void subscribe(String topic, JsonHandler handler) {
    _handlers[topic] = handler;
    if (isConnected) _client?.subscribe(topic, MqttQos.atLeastOnce);
  }

  void unsubscribe(String topic) {
    _handlers.remove(topic);
    if (isConnected) _client?.unsubscribe(topic);
  }

  /// Publica JSON. Devuelve false si no hay conexión.
  bool publishJson(
    String topic,
    Map<String, dynamic> json, {
    bool retain = false,
    MqttQos qos = MqttQos.atLeastOnce,
  }) {
    final c = _client;
    if (c == null || !isConnected) return false;
    final b = MqttClientPayloadBuilder()..addUTF8String(jsonEncode(json));
    try {
      c.publishMessage(topic, qos, b.payload!, retain: retain);
      return true;
    } catch (e) {
      _lastError = e.toString();
      return false;
    }
  }

  /// Borra el mensaje retenido de un tópico (publicando un payload vacío).
  void clearRetained(String topic) {
    final c = _client;
    if (c == null || !isConnected) return;
    final b = MqttClientPayloadBuilder();
    c.publishMessage(topic, MqttQos.atLeastOnce, b.payload!, retain: true);
  }

  Future<void> disconnect() async {
    await _updatesSub?.cancel();
    _updatesSub = null;
    final c = _client;
    _client = null;
    if (c != null) {
      c.autoReconnect = false;
      c.disconnect();
    }
    _setState(MqttLinkState.disconnected);
  }

  Future<void> dispose() async {
    await disconnect();
    await _stateCtrl.close();
  }
}
