// PRUEBA REAL DE COMUNICACIÓN MQTT (sin teléfonos).
//
// Simula en el PC un NODO y un CUIDADOR usando el MISMO MqttService que la
// app, conectados a un broker REAL, y mide tiempos:
//   1. Last Will / status retenido
//   2. Publicación de un evento SOS (nodo → cuidador)
//   3. Comando locate + ack (cuidador → nodo → cuidador)
//   4. Geocercas retenidas (cuidador → nodo)
//
// Uso (desde mobile_app/):
//   dart run tool/mqtt_smoke_test.dart                      (broker público)
//   dart run tool/mqtt_smoke_test.dart localhost 1883       (Mosquitto local)
//   dart run tool/mqtt_smoke_test.dart HOST 8883 tls USUARIO CONTRASEÑA
//
// Los datos que envía son FICTICIOS (coordenadas de la Plaza de Armas de
// Arequipa) y usan un deviceId aleatorio.

import 'dart:async';
import 'dart:io';

import 'package:smartcare_geotracker/core/config/app_config.dart';
import 'package:smartcare_geotracker/services/mqtt/mqtt_service.dart';
import 'package:smartcare_geotracker/services/mqtt/topics.dart';
import 'package:uuid/uuid.dart';

Future<void> main(List<String> args) async {
  final cfg = args.isEmpty
      ? BrokerConfig.publicTestBroker
      : BrokerConfig(
          host: args[0],
          port: args.length > 1 ? int.parse(args[1]) : 1883,
          useTls: args.length > 2 && args[2] == 'tls',
          username: args.length > 3 ? args[3] : '',
          password: args.length > 4 ? args[4] : '',
        );
  final deviceId = const Uuid().v4();
  stdout.writeln('Broker: ${cfg.description}\ndeviceId de prueba: $deviceId\n');

  final node = MqttService(config: cfg, clientId: 'smoke-node-${deviceId.substring(0, 6)}');
  final cg = MqttService(config: cfg, clientId: 'smoke-cg-${deviceId.substring(0, 6)}');
  var passed = 0;
  var failed = 0;
  void check(String name, bool ok, [String extra = '']) {
    ok ? passed++ : failed++;
    stdout.writeln('${ok ? "[OK]   " : "[FALLA]"} $name $extra');
  }

  // --- Conexión
  var sw = Stopwatch()..start();
  final nodeOk = await node.connect(
      willTopic: Topics.status(deviceId), willPayload: {'online': false});
  check('Nodo conecta al broker', nodeOk, '(${sw.elapsedMilliseconds} ms) ${node.lastError ?? ""}');
  sw = Stopwatch()..start();
  final cgOk = await cg.connect();
  check('Cuidador conecta al broker', cgOk, '(${sw.elapsedMilliseconds} ms) ${cg.lastError ?? ""}');
  if (!nodeOk || !cgOk) exit(1);

  // --- 1. Status retenido: el nodo publica ANTES de que el cuidador se suscriba
  node.publishJson(Topics.status(deviceId), {'online': true, 'ts': _now()}, retain: true);
  await Future<void>.delayed(const Duration(milliseconds: 800));
  final status = Completer<Map<String, dynamic>>();
  cg.subscribe(Topics.status(deviceId), (_, j) {
    if (!status.isCompleted) status.complete(j);
  });
  final st = await status.future.timeout(const Duration(seconds: 10), onTimeout: () => {});
  check('Mensaje RETENIDO de estado llega al suscriptor tardío', st['online'] == true);

  // --- 2. Evento SOS nodo → cuidador
  final ev = Completer<int>();
  cg.subscribe(Topics.events(deviceId), (_, j) {
    if (!ev.isCompleted) ev.complete(_now() - (j['ts'] as int));
  });
  await Future<void>.delayed(const Duration(milliseconds: 500));
  node.publishJson(Topics.events(deviceId), {
    'eventId': const Uuid().v4(),
    'type': 'sos',
    'ts': _now(),
    'simulated': true,
    'location': {'lat': -16.39889, 'lng': -71.53694, 'acc': 8.0, 'ts': _now()},
  });
  final delay = await ev.future.timeout(const Duration(seconds: 10), onTimeout: () => -1);
  check('Evento SOS llega al cuidador', delay >= 0, '(retardo $delay ms)');

  // --- 3. Comando locate y ack (ida y vuelta)
  node.subscribe(Topics.cmd(deviceId), (_, j) {
    node.publishJson(Topics.cmdAck(deviceId), {'cmdId': j['cmdId'], 'ok': true, 'ts': _now()});
  });
  final ack = Completer<int>();
  final sent = <String, int>{};
  cg.subscribe(Topics.cmdAck(deviceId), (_, j) {
    final t0 = sent[j['cmdId']];
    if (t0 != null && !ack.isCompleted) ack.complete(_now() - t0);
  });
  await Future<void>.delayed(const Duration(milliseconds: 500));
  final cmdId = const Uuid().v4();
  sent[cmdId] = _now();
  cg.publishJson(Topics.cmd(deviceId), {'cmdId': cmdId, 'type': 'locate', 'from': 'smoke', 'ts': _now()});
  final rtt = await ack.future.timeout(const Duration(seconds: 10), onTimeout: () => -1);
  check('Comando locate → ack (ida y vuelta)', rtt >= 0, '(RTT $rtt ms)');

  // --- 4. Geocercas retenidas
  cg.publishJson(Topics.geofences(deviceId), {
    'version': 1,
    'geofences': [
      {'id': 'casa', 'name': 'Casa', 'lat': -16.39889, 'lng': -71.53694, 'radius_m': 150, 'active': true}
    ]
  }, retain: true);
  await Future<void>.delayed(const Duration(milliseconds: 800));
  final gf = Completer<int>();
  node.subscribe(Topics.geofences(deviceId), (_, j) {
    if (!gf.isCompleted) gf.complete((j['geofences'] as List).length);
  });
  final n = await gf.future.timeout(const Duration(seconds: 10), onTimeout: () => -1);
  check('Geocercas retenidas llegan al nodo', n == 1);

  // Limpieza de mensajes retenidos de prueba
  cg.clearRetained(Topics.geofences(deviceId));
  node.clearRetained(Topics.status(deviceId));
  await Future<void>.delayed(const Duration(milliseconds: 500));
  await node.dispose();
  await cg.dispose();
  stdout.writeln('\nResultado: $passed OK, $failed fallas');
  exit(failed == 0 ? 0 : 1);
}

int _now() => DateTime.now().toUtc().millisecondsSinceEpoch;
