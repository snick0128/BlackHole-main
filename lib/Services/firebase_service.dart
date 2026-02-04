import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Sends OTP to the given phone number
  Future<void> sendOtp({
    required String phoneNumber,
    required Function(String verificationId) codeSent,
    required Function(String error) onError,
    required VoidCallback onAutoRetrievalTimeout,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: '+91$phoneNumber',
        verificationCompleted: (PhoneAuthCredential credential) {},
        verificationFailed: (FirebaseAuthException e) {
          onError(e.message ?? "OTP verification failed");
        },
        codeSent: (String verificationId, int? resendToken) {
          codeSent(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          onAutoRetrievalTimeout();
        },
      );
    } catch (e) {
      onError(e.toString());
    }
  }

  /// Verifies OTP and signs in
  Future<UserCredential?> verifyOtp({
    required String verificationId,
    required String smsCode,
    required Function(String error) onError,
  }) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      return await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      onError(e.message ?? "Invalid OTP");
      return null;
    }
  }

  /// Signs out current user
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Gets current user
  User? getCurrentUser() {
    return _auth.currentUser;
  }
}
