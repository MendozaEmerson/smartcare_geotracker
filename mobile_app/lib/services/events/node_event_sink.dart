import 'package:flutter/foundation.dart';

import '../../models/node_event.dart';

/// Destino de los eventos del nodo sensor.
///
/// El nodo no sabe CÓMO se transmite un evento; solo llama a [publish].
/// - Fase 4: [LocalOnlyEventSink] → el evento se queda en el teléfono.
/// - Fase 5: `MqttEventSink` → publica en el broker MQTT y registra en la nube.
/// Este patrón (inversión de dependencias) permite probar el nodo sin red.
abstract class NodeEventSink {
  /// true si los eventos salen del teléfono (comunicación real).
  bool get isRemote;
  String get description;
  Future<void> publish(NodeEvent event);
}

/// Implementación de la Fase 4: NO transmite nada. Se declara explícitamente
/// para que la interfaz muestre "solo local" y nadie crea que hay conexión IoT.
class LocalOnlyEventSink implements NodeEventSink {
  @override
  bool get isRemote => false;

  @override
  String get description => 'Solo local (sin transmisión; MQTT llega en la Fase 5)';

  @override
  Future<void> publish(NodeEvent event) async {
    debugPrint('[LocalOnlyEventSink] ${event.toJson()}');
  }
}
