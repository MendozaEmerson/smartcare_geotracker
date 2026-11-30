import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../models/geofence.dart';
import '../../models/node_event.dart';

/// Autenticación y persistencia en Firebase (OPCIONAL).
///
/// Si `FirebaseEnv.isConfigured` es false, [enabled] es false y todos los
/// métodos de escritura no hacen nada: la app funciona en "modo demo local".
/// La interfaz siempre muestra en qué modo está.
class FirebaseServices {
  bool _enabled = false;
  bool get enabled => _enabled;
  String? initError;

  Future<void> init() async {
    if (!FirebaseEnv.isConfigured) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: FirebaseEnv.apiKey,
          appId: FirebaseEnv.appId,
          projectId: FirebaseEnv.projectId,
          messagingSenderId: FirebaseEnv.messagingSenderId,
          storageBucket: FirebaseEnv.storageBucket,
        ),
      );
      _enabled = true;
    } catch (e) {
      initError = e.toString();
      debugPrint('Firebase no se pudo iniciar: $e');
    }
  }

  User? get currentUser => _enabled ? FirebaseAuth.instance.currentUser : null;

  // ---------------- Autenticación ----------------
  Future<User> register({
    required String email,
    required String password,
    required String displayName,
    required String role,
  }) async {
    final cred = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);
    final user = cred.user!;
    await user.updateDisplayName(displayName);
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'displayName': displayName,
      'email': email,
      'role': role,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return user;
  }

  Future<User> signIn(String email, String password) async {
    final cred = await FirebaseAuth.instance
        .signInWithEmailAndPassword(email: email, password: password);
    return cred.user!;
  }

  Future<String?> roleOf(String uid) async {
    final d = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    return d.data()?['role'] as String?;
  }

  Future<void> signOut() async {
    if (_enabled) await FirebaseAuth.instance.signOut();
  }

  /// Traduce los códigos de error de Firebase a mensajes comprensibles.
  static String friendlyError(Object e) {
    if (e is FirebaseAuthException) {
      return switch (e.code) {
        'invalid-email' => 'El correo no es válido.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' =>
          'Correo o contraseña incorrectos.',
        'email-already-in-use' => 'Ya existe una cuenta con ese correo.',
        'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
        'network-request-failed' => 'Sin conexión a Internet.',
        _ => 'Error de autenticación (${e.code}).',
      };
    }
    return e.toString();
  }

  // ---------------- Persistencia ----------------
  DocumentReference<Map<String, dynamic>> _device(String id) =>
      FirebaseFirestore.instance.collection('devices').doc(id);

  /// Registra (o actualiza) el dispositivo de la persona monitoreada con su
  /// consentimiento. Solo el dueño puede escribirlo (ver firestore.rules).
  Future<void> upsertDevice({
    required String deviceId,
    required String displayName,
    required Map<String, dynamic> consent,
  }) async {
    final u = currentUser;
    if (u == null) return;
    await _device(deviceId).set({
      'ownerUid': u.uid,
      'displayName': displayName,
      'nodeType': 'phone',
      'consent': consent,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Autoriza a un cuidador (tras aceptar la solicitud de vínculo).
  Future<void> addCaregiver(String deviceId, String caregiverUid) async {
    if (currentUser == null) return;
    await _device(deviceId).set({
      'caregiverIds': FieldValue.arrayUnion([caregiverUid]),
    }, SetOptions(merge: true));
  }

  Future<void> removeCaregiver(String deviceId, String caregiverUid) async {
    if (currentUser == null) return;
    await _device(deviceId).set({
      'caregiverIds': FieldValue.arrayRemove([caregiverUid]),
    }, SetOptions(merge: true));
  }

  /// Guarda una alerta en el historial en la nube (90 días, ver TTL).
  Future<void> logEvent(String deviceId, NodeEvent e) async {
    if (currentUser == null) return;
    await _device(deviceId).collection('events').doc(e.eventId).set({
      ...e.toJson(),
      'expireAt': Timestamp.fromDate(e.time.add(const Duration(days: 90))),
    });
  }

  Future<List<NodeEvent>> loadEvents(String deviceId, {int limit = 100}) async {
    if (currentUser == null) return const [];
    final q = await _device(deviceId)
        .collection('events')
        .orderBy('ts', descending: true)
        .limit(limit)
        .get();
    return q.docs.map((d) => NodeEvent.tryParse(d.data())).whereType<NodeEvent>().toList();
  }

  Future<void> saveGeofences(String deviceId, List<Geofence> fences) async {
    if (currentUser == null) return;
    final col = _device(deviceId).collection('geofences');
    final batch = FirebaseFirestore.instance.batch();
    final existing = await col.get();
    for (final d in existing.docs) {
      if (!fences.any((f) => f.id == d.id)) batch.delete(d.reference);
    }
    for (final f in fences) {
      batch.set(col.doc(f.id), {...f.toJson(), 'updatedBy': currentUser!.uid});
    }
    await batch.commit();
  }

  /// Borra el historial de eventos del dispositivo en la nube.
  Future<void> deleteEvents(String deviceId) async {
    if (currentUser == null) return;
    final q = await _device(deviceId).collection('events').get();
    for (final d in q.docs) {
      await d.reference.delete();
    }
  }
}
