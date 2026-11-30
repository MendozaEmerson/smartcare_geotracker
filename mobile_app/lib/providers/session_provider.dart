import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../services/cloud/firebase_services.dart';
import '../services/storage/settings_store.dart';

/// Rol elegido en el teléfono.
enum UserRole { monitored, caregiver }

extension UserRoleX on UserRole {
  String get code => this == UserRole.monitored ? 'monitored' : 'caregiver';
  String get label =>
      this == UserRole.monitored ? 'Persona monitoreada' : 'Familiar / cuidador';
  static UserRole? fromCode(String? c) => switch (c) {
        'monitored' => UserRole.monitored,
        'caregiver' => UserRole.caregiver,
        _ => null,
      };
}

/// Sesión del usuario: rol, identidad y consentimiento.
///
/// - Con Firebase: la identidad es el uid de Firebase Authentication.
/// - Sin Firebase ("modo demo local"): identidad = UUID local + nombre. La
///   interfaz lo indica claramente; no es una autenticación real.
class SessionProvider extends ChangeNotifier {
  SessionProvider(this.store, this.cloud);

  final SettingsStore store;
  final FirebaseServices cloud;

  UserRole? _role;
  UserRole? get role => _role;

  String _userId = '';
  String get userId => _userId;

  String _displayName = '';
  String get displayName => _displayName;

  bool _signedIn = false;
  bool get signedIn => _signedIn;

  Map<String, dynamic>? _consent;
  Map<String, dynamic>? get consent => _consent;
  bool get hasConsent => _consent?['accepted'] == true;

  bool get usesFirebase => cloud.enabled;

  Future<void> load() async {
    _role = UserRoleX.fromCode(store.getString('session.role'));
    _displayName = store.getString('session.name') ?? '';
    _consent = (store.getJson('session.consent') as Map?)?.cast<String, dynamic>();
    if (cloud.enabled) {
      final u = cloud.currentUser;
      _signedIn = u != null;
      _userId = u?.uid ?? '';
      if (u != null && _displayName.isEmpty) _displayName = u.displayName ?? '';
    } else {
      _userId = store.getString('session.localId') ?? '';
      if (_userId.isEmpty) {
        _userId = const Uuid().v4();
        await store.setString('session.localId', _userId);
      }
      _signedIn = _displayName.isNotEmpty;
    }
    notifyListeners();
  }

  Future<void> chooseRole(UserRole r) async {
    _role = r;
    await store.setString('session.role', r.code);
    notifyListeners();
  }

  /// Modo demo local: solo se guarda el nombre.
  Future<void> setLocalProfile(String name) async {
    _displayName = name.trim();
    await store.setString('session.name', _displayName);
    _signedIn = true;
    notifyListeners();
  }

  Future<void> register(String email, String password, String name) async {
    final u = await cloud.register(
        email: email, password: password, displayName: name, role: _role!.code);
    await _afterFirebaseLogin(u.uid, name);
  }

  Future<void> signIn(String email, String password) async {
    final u = await cloud.signIn(email, password);
    final remoteRole = UserRoleX.fromCode(await cloud.roleOf(u.uid));
    if (remoteRole != null && remoteRole != _role) {
      await chooseRole(remoteRole);
    }
    await _afterFirebaseLogin(u.uid, u.displayName ?? email.split('@').first);
  }

  Future<void> _afterFirebaseLogin(String uid, String name) async {
    _userId = uid;
    _displayName = name;
    await store.setString('session.name', name);
    _signedIn = true;
    notifyListeners();
  }

  /// Consentimiento de la persona monitoreada (o de su representante legal).
  Future<void> giveConsent({required bool byRepresentative, String? representativeName}) async {
    _consent = {
      'accepted': true,
      'grantedBy': byRepresentative ? 'representative' : 'self',
      'representativeName': representativeName,
      'acceptedAt': DateTime.now().toUtc().toIso8601String(),
      'policyVersion': '1.0',
    };
    await store.setJson('session.consent', _consent!);
    notifyListeners();
  }

  Future<void> revokeConsent() async {
    _consent = null;
    await store.remove('session.consent');
    notifyListeners();
  }

  /// Cierra sesión y vuelve a la pantalla de bienvenida.
  Future<void> signOut() async {
    await cloud.signOut();
    _signedIn = false;
    _role = null;
    _displayName = '';
    await store.remove('session.role');
    await store.remove('session.name');
    notifyListeners();
  }
}
