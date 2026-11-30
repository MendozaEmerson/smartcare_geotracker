import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/mqtt/mqtt_service.dart';
import 'status_chip.dart';

/// Chip con el estado de la conexión MQTT.
StatusChip mqttChip(BuildContext context, MqttLinkState s, String broker, String? error) {
  final (label, color, icon) = switch (s) {
    MqttLinkState.connected => ('Conectado (MQTT)', AppTheme.ok, Icons.cloud_done),
    MqttLinkState.connecting => ('Conectando…', AppTheme.warning, Icons.cloud_sync),
    MqttLinkState.error => ('Error de conexión', AppTheme.emergency, Icons.cloud_off),
    MqttLinkState.disconnected => ('Desconectado', Colors.grey, Icons.cloud_off),
  };
  return StatusChip(
    icon: icon,
    label: label,
    color: color,
    onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Broker: $broker${error != null ? "\nÚltimo error: $error" : ""}'),
    )),
  );
}

StatusChip networkChip(String network) => StatusChip(
      icon: network == 'sin conexión' ? Icons.signal_wifi_off : Icons.network_check,
      label: 'Internet: $network',
      color: network == 'sin conexión' ? AppTheme.emergency : AppTheme.ok,
    );
