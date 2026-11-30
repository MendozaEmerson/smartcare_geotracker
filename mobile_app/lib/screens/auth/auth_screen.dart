import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/cloud/firebase_services.dart';

/// Pantallas 2 y 3 — Inicio de sesión y registro.
///
/// - Con Firebase configurado: correo + contraseña reales (Firebase Auth).
/// - Sin Firebase: "modo demo local", solo se pide un nombre. Se informa
///   claramente que NO hay autenticación en la nube.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final s = context.read<SessionProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!s.usesFirebase) {
        await s.setLocalProfile(_name.text);
      } else if (_register) {
        await s.register(_email.text.trim(), _pass.text, _name.text.trim());
      } else {
        await s.signIn(_email.text.trim(), _pass.text);
      }
    } catch (e) {
      setState(() => _error = FirebaseServices.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    final cloud = s.usesFirebase;
    return Scaffold(
      appBar: AppBar(
        title: Text(!cloud ? 'Tu perfil' : (_register ? 'Crear cuenta' : 'Iniciar sesión')),
        leading: BackButton(onPressed: () => s.signOut()),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.badge),
                label: Text('Rol: ${s.role?.label ?? ""}'),
              ),
            ),
            const SizedBox(height: 12),
            if (!cloud)
              Card(
                color: Colors.amber.shade50,
                margin: EdgeInsets.zero,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Modo demo local: Firebase no está configurado, así que no hay '
                    'cuentas en la nube. Solo se guarda tu nombre en este teléfono. '
                    'Para usar cuentas reales, configura Firebase (ver manual).',
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (!cloud || _register)
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Nombre (lo verá tu familiar)', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Escribe tu nombre' : null,
              ),
            if (cloud) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                    labelText: 'Correo electrónico', border: OutlineInputBorder()),
                validator: (v) => (v == null || !v.contains('@')) ? 'Correo no válido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pass,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Contraseña', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppTheme.emergency)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              child: _busy
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(!cloud ? 'Continuar' : (_register ? 'Crear cuenta' : 'Entrar')),
            ),
            if (cloud)
              TextButton(
                onPressed: () => setState(() => _register = !_register),
                child: Text(_register
                    ? 'Ya tengo cuenta: iniciar sesión'
                    : 'No tengo cuenta: registrarme'),
              ),
          ],
        ),
      ),
    );
  }
}
