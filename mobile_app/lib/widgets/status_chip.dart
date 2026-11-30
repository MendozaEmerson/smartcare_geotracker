import 'package:flutter/material.dart';

/// Indicador de estado con icono + texto (nunca solo color, por
/// accesibilidad para personas con daltonismo).
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, color: color, size: 20),
      label: Text(label),
      side: BorderSide(color: color.withValues(alpha: 0.6)),
      onPressed: onTap,
    );
  }
}
