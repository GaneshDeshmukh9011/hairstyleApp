import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants/app_constants.dart';
import '../models/app_user.dart';

class AuthRepository {
  AuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authChanges() => _auth.authStateChanges();

  Future<void> signIn(String email, String password) {
    return _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() => _auth.signOut();

  Future<bool> isPlatformAdmin(String uid) async {
    final doc = await _db.collection('platform_admins').doc(uid).get();
    return doc.exists;
  }

  Stream<AppUser?> watchProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map(
          (doc) => doc.exists ? AppUser.fromDoc(doc) : null,
        );
  }

  Future<void> updateProfile(String uid, {required String name, required String phone}) {
    return _db.collection('users').doc(uid).update({
      'name': name.trim(),
      'phone': phone.trim(),
    });
  }

  /// Creates the login, the salon (with a 14-day trial), the owner profile
  /// and a starter set of services and the default Sunday offer.
  Future<void> registerOwner({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String salonName,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    final user = cred.user!;
    late final DocumentReference<Map<String, dynamic>> salonRef;
    try {
      salonRef = _db.collection('salons').doc();
      final batch = _db.batch();
      batch.set(salonRef, {
        'name': salonName.trim(),
        'ownerId': user.uid,
        'ownerName': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'address': '',
        'openTime': '10:00',
        'closeTime': '21:00',
        'holidays': <int>[],
        'slotMinutes': 30,
        'bookingEnabled': true,
        'logoUrl': '',
        'status': 'trial',
        'plan': 'trial',
        'trialEndsAt': Timestamp.fromDate(
            DateTime.now().add(const Duration(days: kTrialDays))),
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_db.collection('users').doc(user.uid), {
        'role': AppRoles.owner,
        'salonId': salonRef.id,
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (e) {
      await user.delete(); // don't leave a half-created account behind
      rethrow;
    }

    // Starter data. Not critical, so failures are ignored.
    try {
      final b = _db.batch();
      const defaults = [
        ['Haircut', 150],
        ['Beard Styling', 100],
        ['Haircut + Beard', 220],
        ['Hair Spa', 500],
        ['Facial', 400],
      ];
      for (final s in defaults) {
        b.set(salonRef.collection('services').doc(), {
          'name': s[0],
          'price': (s[1] as int).toDouble(),
          'durationMin': 30.0,
          'active': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      b.set(salonRef.collection('offers').doc(), {
        'title': 'Sunday Special - Haircut ₹99',
        'category': 'Sunday Special',
        'type': 'fixedPrice',
        'value': 99.0,
        'serviceName': 'Haircut',
        'days': ['Sun'],
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await b.commit();
    } catch (_) {}
  }

  Future<void> registerCustomer({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    final user = cred.user!;
    try {
      await _db.collection('users').doc(user.uid).set({
        'role': AppRoles.customer,
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      await user.delete();
      rethrow;
    }
  }
}
