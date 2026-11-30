/// Contrato de tópicos MQTT (idéntico en el teléfono y en el firmware ESP32).
///
///   smartcare/v1/devices/{deviceId}/status               nodo → (retenido, Last Will)
///   smartcare/v1/devices/{deviceId}/telemetry/location   nodo → (retenido)
///   smartcare/v1/devices/{deviceId}/telemetry/accel      nodo → (resumen 1 Hz)
///   smartcare/v1/devices/{deviceId}/events               nodo →
///   smartcare/v1/devices/{deviceId}/cmd                  cuidador → nodo
///   smartcare/v1/devices/{deviceId}/cmd/ack              nodo →
///   smartcare/v1/devices/{deviceId}/config/geofences     cuidador → nodo (retenido)
///   smartcare/v1/pair/{codigo}/request                   cuidador → nodo
///   smartcare/v1/pair/{codigo}/response                  nodo → cuidador
class Topics {
  static const root = 'smartcare/v1';

  static String device(String id) => '$root/devices/$id';
  static String status(String id) => '${device(id)}/status';
  static String location(String id) => '${device(id)}/telemetry/location';
  static String accel(String id) => '${device(id)}/telemetry/accel';
  static String events(String id) => '${device(id)}/events';
  static String cmd(String id) => '${device(id)}/cmd';
  static String cmdAck(String id) => '${device(id)}/cmd/ack';
  static String geofences(String id) => '${device(id)}/config/geofences';

  static String pairRequest(String code) => '$root/pair/$code/request';
  static String pairResponse(String code) => '$root/pair/$code/response';
}
