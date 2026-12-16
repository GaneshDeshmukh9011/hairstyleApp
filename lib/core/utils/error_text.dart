import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

String friendlyError(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'network-request-failed':
        return 'No internet connection. Please try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again.';
    }
    return e.message ?? 'Authentication error.';
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') {
      return 'Not allowed. If you were booking, that time may have just been taken, '
          'or the salon subscription may have ended.';
    }
    return e.message ?? 'Database error.';
  }
  if (e is StateError) return e.message;
  return 'Something went wrong. Please try again.';
}
