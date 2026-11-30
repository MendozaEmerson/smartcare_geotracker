import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../models/geo_fix.dart';

/// Resultado del flujo de permisos de ubicación.
enum LocationAccess {
  granted,
  serviceDisabled,
  denied,
  deniedForever,
}

extension LocationAccessX on LocationAccess {
  String get label => switch (this) {
        LocationAccess.granted => 'Permiso concedido',
        LocationAccess.serviceDisabled => 'GPS del teléfono apagado',
        LocationAccess.denied => 'Permiso denegado',
        LocationAccess.deniedForever =>
          'Permiso bloqueado: actívalo en Ajustes',
      };
}

/// Acceso al GNSS (GPS, GLONASS, Galileo, BeiDou) del teléfono.
///
/// En Android, geolocator usa el *Fused Location Provider* de Google Play
/// Services, que combina satélites, Wi-Fi y antenas celulares. Por eso en
/// interiores puede dar una posición (menos precisa) aunque no vea satélites.
class LocationService {
  /// Flujo de permisos (ver 04_nodo_sensor.md §3):
  ///  1. ¿Está encendida la ubicación del teléfono?
  ///  2. ¿Qué permiso tiene la app?
  ///  3. Si falta, pedirlo (Android muestra su diálogo del sistema).
  Future<LocationAccess> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    return switch (p) {
      LocationPermission.always ||
      LocationPermission.whileInUse =>
        LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  Future<bool> openAppSettings() => Geolocator.openAppSettings();
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  /// Cambios del interruptor de ubicación (el usuario apaga/enciende el GPS).
  Stream<bool> serviceEnabledStream() => Geolocator.getServiceStatusStream()
      .map((s) => s == ServiceStatus.enabled);

  Future<bool> isServiceEnabled() => Geolocator.isLocationServiceEnabled();

  /// Ubicación actual "fresca" (usada para el SOS y la solicitud bajo
  /// demanda). Puede tardar varios segundos en un arranque en frío del GPS.
  Future<GeoFix> getCurrent({Duration timeout = const Duration(seconds: 20)}) async {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: timeout,
      ),
    );
    return _toFix(p);
  }

  /// Última ubicación conocida (instantánea, puede estar desactualizada).
  Future<GeoFix?> getLastKnown() async {
    final p = await Geolocator.getLastKnownPosition();
    return p == null ? null : _toFix(p);
  }

  /// Actualizaciones periódicas. [interval]: cada cuánto se pide un fix;
  /// [distanceFilterM]: solo notificar si se movió al menos esa distancia
  /// (0 = notificar siempre). Intervalos cortos gastan más batería.
  ///
  /// [keepAliveInBackground]: inicia un SERVICIO EN PRIMER PLANO de Android
  /// con una notificación permanente. Así el sistema no detiene la app al
  /// apagar la pantalla (Fase 7). Es la forma que Android permite y exige
  /// para medir en segundo plano de manera visible para el usuario.
  Stream<GeoFix> watch({
    Duration interval = const Duration(seconds: 10),
    int distanceFilterM = 0,
    bool keepAliveInBackground = false,
  }) =>
      Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilterM,
          intervalDuration: interval,
          foregroundNotificationConfig: keepAliveInBackground
              ? const ForegroundNotificationConfig(
                  notificationTitle: 'SmartCare: monitoreo activo',
                  notificationText:
                      'Se comparte tu ubicación con tus familiares vinculados '
                      'y se vigilan posibles caídas.',
                  enableWakeLock: true,
                  setOngoing: true,
                )
              : null,
        ),
      ).map(_toFix);

  GeoFix _toFix(Position p) => GeoFix(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyM: p.accuracy,
        altitudeM: p.altitude,
        speedMps: p.speed,
        headingDeg: p.heading,
        timestamp: p.timestamp,
        isMocked: p.isMocked,
      );
}
