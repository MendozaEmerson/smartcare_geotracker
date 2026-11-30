import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';

/// Almacenamiento local de la app.
///  - SharedPreferences: datos no sensibles (rol, historial, geocercas).
///  - FlutterSecureStorage (Android Keystore): contraseña del broker.
class SettingsStore {
  SettingsStore._(this._prefs);

  final SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  static Future<SettingsStore> open() async =>
      SettingsStore._(await SharedPreferences.getInstance());

  String? getString(String k) => _prefs.getString(k);
  Future<void> setString(String k, String v) => _prefs.setString(k, v);
  bool? getBool(String k) => _prefs.getBool(k);
  Future<void> setBool(String k, bool v) => _prefs.setBool(k, v);
  Future<void> remove(String k) => _prefs.remove(k);

  dynamic getJson(String k) {
    final s = _prefs.getString(k);
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  Future<void> setJson(String k, Object v) => _prefs.setString(k, jsonEncode(v));

  // ---------------- Broker ----------------
  Future<BrokerConfig> loadBroker() async {
    final host = _prefs.getString('broker.host');
    if (host == null || host.isEmpty) return BrokerConfig.fromEnvironment();
    String password = '';
    try {
      password = await _secure.read(key: 'broker.password') ?? '';
    } catch (_) {}
    return BrokerConfig(
      host: host,
      port: _prefs.getInt('broker.port') ?? 8883,
      useTls: _prefs.getBool('broker.tls') ?? true,
      username: _prefs.getString('broker.user') ?? '',
      password: password,
    );
  }

  Future<void> saveBroker(BrokerConfig c) async {
    await _prefs.setString('broker.host', c.host);
    await _prefs.setInt('broker.port', c.port);
    await _prefs.setBool('broker.tls', c.useTls);
    await _prefs.setString('broker.user', c.username);
    await _secure.write(key: 'broker.password', value: c.password);
  }

  Future<void> resetBroker() async {
    for (final k in ['broker.host', 'broker.port', 'broker.tls', 'broker.user']) {
      await _prefs.remove(k);
    }
    await _secure.delete(key: 'broker.password');
  }

  Future<void> clearAll() async {
    await _prefs.clear();
    await _secure.deleteAll();
  }
}
