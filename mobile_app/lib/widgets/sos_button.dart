import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Botón SOS grande. Requiere MANTENER PULSADO ~1 s para evitar
/// activaciones accidentales (p. ej. en el bolsillo); un toque corto solo
/// muestra la instrucción.
class SosButton extends StatefulWidget {
  const SosButton({super.key, required this.onActivated, this.size = 140});

  final Future<void> Function() onActivated;
  final double size;

  @override
  State<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<SosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..addStatusListener((s) async {
      if (s == AnimationStatus.completed) {
        setState(() => _sending = true);
        await widget.onActivated();
        if (mounted) {
          setState(() => _sending = false);
          _hold.reset();
        }
      }
    });

  bool _sending = false;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Botón de emergencia SOS. Mantén pulsado un segundo.',
      child: GestureDetector(
        onTapDown: (_) => _hold.forward(),
        onTapUp: (_) {
          if (_hold.status != AnimationStatus.completed) {
            _hold.reverse();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Mantén pulsado el botón SOS durante 1 segundo')));
          }
        },
        onTapCancel: () {
          if (_hold.status != AnimationStatus.completed) _hold.reverse();
        },
        child: AnimatedBuilder(
          animation: _hold,
          builder: (context, _) => SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: _hold.value,
                  strokeWidth: 10,
                  color: Colors.white,
                  backgroundColor: AppTheme.emergency.withValues(alpha: 0.3),
                ),
              ),
              Container(
                width: widget.size - 20,
                height: widget.size - 20,
                decoration: const BoxDecoration(
                  color: AppTheme.emergency,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(blurRadius: 12, color: Colors.black26)],
                ),
                alignment: Alignment.center,
                child: _sending
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('SOS',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 40,
                            fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
