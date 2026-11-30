/// Una lectura de posición (un "fix" GNSS) normalizada para todo el sistema.
///
/// Es independiente del paquete geolocator: así el resto del código (MQTT,
/// Firestore, geocercas) no depende de una librería concreta y el ESP32 puede
/// enviar exactamente el mismo formato JSON.
class GeoFix {
  final double latitude;
  final double longitude;

  /// Radio de incertidumbre horizontal en metros (68 % de confianza en
  /// Android). "±8 m" significa que la posición real está, con probabilidad
  /// ~68 %, dentro de un círculo de 8 m alrededor del punto.
  final double accuracyM;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;
  final DateTime timestamp;

  /// true si Android reporta que la ubicación proviene de una app de
  /// "ubicación simulada" (opciones de desarrollador).
  final bool isMocked;

  /// Origen del dato: 'phone_gps' (teléfono) o 'esp32_neo6m' (Fase 9).
  final String source;

  const GeoFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.timestamp,
    this.altitudeM,
    this.speedMps,
    this.headingDeg,
    this.isMocked = false,
    this.source = 'phone_gps',
  });

  Map<String, dynamic> toJson() => {
        'lat': latitude,
        'lng': longitude,
        'acc': double.parse(accuracyM.toStringAsFixed(1)),
        if (altitudeM != null) 'alt': double.parse(altitudeM!.toStringAsFixed(1)),
        if (speedMps != null) 'spd': double.parse(speedMps!.toStringAsFixed(2)),
        if (headingDeg != null) 'hdg': double.parse(headingDeg!.toStringAsFixed(1)),
        'ts': timestamp.toUtc().millisecondsSinceEpoch,
        'mock': isMocked,
        'src': source,
      };

  factory GeoFix.fromJson(Map<String, dynamic> j) => GeoFix(
        latitude: (j['lat'] as num).toDouble(),
        longitude: (j['lng'] as num).toDouble(),
        accuracyM: (j['acc'] as num?)?.toDouble() ?? -1,
        altitudeM: (j['alt'] as num?)?.toDouble(),
        speedMps: (j['spd'] as num?)?.toDouble(),
        headingDeg: (j['hdg'] as num?)?.toDouble(),
        timestamp: DateTime.fromMillisecondsSinceEpoch(
            (j['ts'] as num).toInt(),
            isUtc: true),
        isMocked: j['mock'] as bool? ?? false,
        source: j['src'] as String? ?? 'phone_gps',
      );

  @override
  String toString() =>
      '(${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}) ±${accuracyM.toStringAsFixed(0)} m';
}
