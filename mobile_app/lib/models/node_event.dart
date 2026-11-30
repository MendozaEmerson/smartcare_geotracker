import 'package:uuid/uuid.dart';

import 'geo_fix.dart';

/// Tipos de evento que genera el nodo sensor.
enum NodeEventType {
  /// El algoritmo detectó una posible caída y empezó la cuenta regresiva.
  fallSuspected,

  /// Nadie canceló la cuenta regresiva → se emite la alerta de caída.
  fallAlert,

  /// La persona pulsó "Estoy bien" durante la cuenta regresiva.
  fallCancelled,

  /// Un impacto fue descartado (la persona siguió moviéndose, etc.).
  candidateRejected,

  /// La persona pulsó el botón SOS.
  sos,

  /// La persona salió de una zona segura (geocerca).
  geofenceExit,

  /// La persona volvió a entrar en una zona segura.
  geofenceEnter,
}

extension NodeEventTypeX on NodeEventType {
  String get label => switch (this) {
        NodeEventType.fallSuspected => 'Posible caída (verificando)',
        NodeEventType.fallAlert => 'ALERTA DE CAÍDA',
        NodeEventType.fallCancelled => 'Falsa alarma (cancelada)',
        NodeEventType.candidateRejected => 'Impacto descartado',
        NodeEventType.sos => 'ALERTA SOS',
        NodeEventType.geofenceExit => 'SALIÓ DE LA ZONA SEGURA',
        NodeEventType.geofenceEnter => 'Volvió a la zona segura',
      };

  /// Código usado en MQTT y Firestore (contrato de datos).
  String get code => switch (this) {
        NodeEventType.fallSuspected => 'fall_suspected',
        NodeEventType.fallAlert => 'fall_alert',
        NodeEventType.fallCancelled => 'fall_cancelled',
        NodeEventType.candidateRejected => 'candidate_rejected',
        NodeEventType.sos => 'sos',
        NodeEventType.geofenceExit => 'geofence_exit',
        NodeEventType.geofenceEnter => 'geofence_enter',
      };

  /// Eventos que disparan la pantalla de emergencia y la alarma sonora en
  /// el teléfono del cuidador.
  bool get isEmergency =>
      this == NodeEventType.fallAlert ||
      this == NodeEventType.sos ||
      this == NodeEventType.geofenceExit;

  /// Eventos que se transmiten al cuidador (los descartes solo se guardan
  /// localmente: son datos de calibración, no avisos).
  bool get isTransmitted => this != NodeEventType.candidateRejected;

  static NodeEventType? fromCode(String? code) {
    for (final t in NodeEventType.values) {
      if (t.code == code) return t;
    }
    return null;
  }
}

/// Evento del nodo sensor: lo que se muestra en el historial, se publica
/// por MQTT y se guarda en Firestore (si está configurado).
class NodeEvent {
  /// Identificador único (UUID v4). Con QoS 1 un mensaje puede llegar dos
  /// veces: el receptor descarta los eventId repetidos.
  final String eventId;
  final NodeEventType type;
  final DateTime time;
  final GeoFix? location;

  /// true si el evento fue provocado por el MODO DE PRUEBA (datos sintéticos).
  /// Se transmite siempre, para que el cuidador nunca confunda una prueba con
  /// una emergencia real.
  final bool simulated;

  /// Datos técnicos (pico de impacto, ángulo, geocerca, etc.).
  final Map<String, dynamic> details;

  NodeEvent({
    String? eventId,
    required this.type,
    required this.time,
    this.location,
    this.simulated = false,
    this.details = const {},
  }) : eventId = eventId ?? const Uuid().v4();

  Map<String, dynamic> toJson() => {
        'eventId': eventId,
        'type': type.code,
        'ts': time.toUtc().millisecondsSinceEpoch,
        'simulated': simulated,
        if (location != null) 'location': location!.toJson(),
        if (details.isNotEmpty) 'details': details,
      };

  /// Devuelve null si el JSON no corresponde a un evento conocido.
  static NodeEvent? tryParse(Map<String, dynamic> j) {
    final type = NodeEventTypeX.fromCode(j['type'] as String?);
    final ts = j['ts'];
    if (type == null || ts is! num) return null;
    final loc = j['location'];
    return NodeEvent(
      eventId: j['eventId'] as String?,
      type: type,
      time: DateTime.fromMillisecondsSinceEpoch(ts.toInt(), isUtc: true).toLocal(),
      simulated: j['simulated'] as bool? ?? false,
      location: loc is Map<String, dynamic> ? GeoFix.fromJson(loc) : null,
      details: (j['details'] as Map<String, dynamic>?) ?? const {},
    );
  }
}
