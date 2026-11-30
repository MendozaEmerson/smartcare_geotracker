/// Estado del nodo publicado en el tópico `status` (retenido).
///
/// Cuando el nodo se desconecta sin despedirse (sin batería, sin red), el
/// broker publica automáticamente el *Last Will*: `{"online": false}`.
class DeviceStatus {
  final bool online;
  final DateTime? ts;
  final bool gps;
  final bool monitoring;
  final String network;
  final String node;
  final bool tracking;

  const DeviceStatus({
    required this.online,
    this.ts,
    this.gps = false,
    this.monitoring = false,
    this.network = 'desconocida',
    this.node = 'phone',
    this.tracking = false,
  });

  static const unknown = DeviceStatus(online: false);

  Map<String, dynamic> toJson() => {
        'online': online,
        if (ts != null) 'ts': ts!.toUtc().millisecondsSinceEpoch,
        'gps': gps,
        'monitoring': monitoring,
        'net': network,
        'node': node,
        'tracking': tracking,
      };

  factory DeviceStatus.fromJson(Map<String, dynamic> j) => DeviceStatus(
        online: j['online'] as bool? ?? false,
        ts: j['ts'] is num
            ? DateTime.fromMillisecondsSinceEpoch((j['ts'] as num).toInt(), isUtc: true)
                .toLocal()
            : null,
        gps: j['gps'] as bool? ?? false,
        monitoring: j['monitoring'] as bool? ?? false,
        network: j['net'] as String? ?? 'desconocida',
        node: j['node'] as String? ?? 'phone',
        tracking: j['tracking'] as bool? ?? false,
      );
}
