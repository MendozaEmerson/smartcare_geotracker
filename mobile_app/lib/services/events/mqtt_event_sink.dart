import 'dart:collection';

import '../../models/node_event.dart';
import '../cloud/firebase_services.dart';
import '../mqtt/mqtt_service.dart';
import '../mqtt/topics.dart';
import 'node_event_sink.dart';

/// Envía los eventos del nodo al cuidador:
///  1. MQTT `.../events` con QoS 1 (aviso inmediato).
///  2. Firestore `devices/{id}/events` (historial), si Firebase está activo.
///
/// Si no hay conexión, el evento queda en una cola y se reenvía al
/// reconectar (QoS 1 solo garantiza entrega mientras hay sesión).
class MqttEventSink implements NodeEventSink {
  MqttEventSink({
    required this.mqtt,
    required this.deviceId,
    required this.cloud,
  });

  final MqttService mqtt;
  final String deviceId;
  final FirebaseServices cloud;
  final Queue<NodeEvent> _pending = Queue();

  int get pendingCount => _pending.length;

  @override
  bool get isRemote => true;

  @override
  String get description => mqtt.isConnected
      ? 'Transmitiendo por MQTT a ${mqtt.config.host}'
      : 'MQTT desconectado: ${_pending.length} evento(s) en cola';

  @override
  Future<void> publish(NodeEvent event) async {
    if (!mqtt.publishJson(Topics.events(deviceId), event.toJson())) {
      _pending.add(event);
    }
    if (event.type.isEmergency || event.type == NodeEventType.fallCancelled) {
      try {
        await cloud.logEvent(deviceId, event);
      } catch (_) {
        // Sin red: Firestore guarda en caché y sincroniza después.
      }
    }
  }

  /// Reenvía la cola (se llama al reconectar).
  void flush() {
    while (_pending.isNotEmpty && mqtt.isConnected) {
      final e = _pending.first;
      if (!mqtt.publishJson(Topics.events(deviceId), e.toJson())) break;
      _pending.removeFirst();
    }
  }
}
