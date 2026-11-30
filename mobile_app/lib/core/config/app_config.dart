/// Configuración inyectada en tiempo de compilación.
///
/// NUNCA se escriben credenciales en el código. Se pasan así:
///
///   flutter run --dart-define-from-file=config/env.json
///
/// (`config/env.json` está en .gitignore; se entrega `config/env.example.json`).
/// Los datos del broker también pueden cambiarse dentro de la app, en
/// Configuración → Broker MQTT (se guardan en el almacenamiento seguro).
library;

/// Datos de conexión al broker MQTT.
class BrokerConfig {
  final String host;
  final int port;
  final bool useTls;
  final String username;
  final String password;

  const BrokerConfig({
    required this.host,
    required this.port,
    required this.useTls,
    this.username = '',
    this.password = '',
  });

  /// Broker PÚBLICO de HiveMQ. Sin contraseña ni cifrado: cualquiera que
  /// conozca el tópico puede leer los mensajes. SOLO para la primera prueba.
  static const publicTestBroker = BrokerConfig(
    host: 'broker.hivemq.com',
    port: 1883,
    useTls: false,
  );

  bool get isPublicTestBroker => host == publicTestBroker.host;
  bool get isInsecure => !useTls || username.isEmpty;

  /// Valores de `--dart-define`; si no se definieron, broker público de prueba.
  factory BrokerConfig.fromEnvironment() {
    const host = String.fromEnvironment('MQTT_HOST');
    if (host.isEmpty) return publicTestBroker;
    return const BrokerConfig(
      host: host,
      port: int.fromEnvironment('MQTT_PORT', defaultValue: 8883),
      useTls: bool.fromEnvironment('MQTT_TLS', defaultValue: true),
      username: String.fromEnvironment('MQTT_USERNAME'),
      password: String.fromEnvironment('MQTT_PASSWORD'),
    );
  }

  BrokerConfig copyWith({
    String? host,
    int? port,
    bool? useTls,
    String? username,
    String? password,
  }) =>
      BrokerConfig(
        host: host ?? this.host,
        port: port ?? this.port,
        useTls: useTls ?? this.useTls,
        username: username ?? this.username,
        password: password ?? this.password,
      );

  String get description =>
      '$host:$port ${useTls ? "(TLS)" : "(SIN cifrar)"}';
}

/// Configuración de Firebase (opcional). Si falta, la app funciona en
/// "modo demo local": sin cuentas en la nube ni historial en Firestore.
class FirebaseEnv {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get isConfigured =>
      apiKey.isNotEmpty && appId.isNotEmpty && projectId.isNotEmpty;
}
