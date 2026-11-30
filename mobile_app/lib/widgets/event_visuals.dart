import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/node_event.dart';

/// Icono y color de cada tipo de evento (compartido por ambas apps).
IconData eventIcon(NodeEventType t) => switch (t) {
      NodeEventType.fallSuspected => Icons.warning_amber,
      NodeEventType.fallAlert => Icons.personal_injury,
      NodeEventType.fallCancelled => Icons.check_circle_outline,
      NodeEventType.candidateRejected => Icons.do_not_disturb_on_outlined,
      NodeEventType.sos => Icons.sos,
      NodeEventType.geofenceExit => Icons.wrong_location,
      NodeEventType.geofenceEnter => Icons.where_to_vote,
    };

Color? eventColor(NodeEventType t) => switch (t) {
      NodeEventType.fallAlert || NodeEventType.sos || NodeEventType.geofenceExit =>
        AppTheme.emergency,
      NodeEventType.fallSuspected => AppTheme.warning,
      NodeEventType.fallCancelled || NodeEventType.geofenceEnter => AppTheme.ok,
      NodeEventType.candidateRejected => null,
    };

/// "hace 12 s", "hace 3 min"...
String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'hace ${d.inSeconds.clamp(0, 59)} s';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  return 'hace ${d.inDays} d';
}

String hhmmss(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:'
    '${t.second.toString().padLeft(2, '0')}';
