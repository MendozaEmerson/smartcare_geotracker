/// Zona segura circular (centro + radio en metros).
class Geofence {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final double radiusM;
  final bool active;

  const Geofence({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.radiusM,
    this.active = true,
  });

  Geofence copyWith({String? name, double? radiusM, bool? active}) => Geofence(
        id: id,
        name: name ?? this.name,
        lat: lat,
        lng: lng,
        radiusM: radiusM ?? this.radiusM,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'radius_m': radiusM,
        'active': active,
      };

  factory Geofence.fromJson(Map<String, dynamic> j) => Geofence(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Zona',
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        radiusM: (j['radius_m'] as num).toDouble(),
        active: j['active'] as bool? ?? true,
      );
}
