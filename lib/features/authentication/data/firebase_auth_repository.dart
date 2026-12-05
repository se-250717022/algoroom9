import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth_repository.dart';

const authEnabled = bool.fromEnvironment('ALGOROOM_AUTH');

final authRepositoryProvider = FutureProvider<AuthRepository?>((ref) async {
  if (!authEnabled) return null;
  if (!kIsWeb &&
      defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return null;
  }
  const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  const appId = String.fromEnvironment('FIREBASE_APP_ID');
  const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  if (Firebase.apps.isEmpty &&
      (apiKey.isEmpty ||
          appId.isEmpty ||
          senderId.isEmpty ||
          projectId.isEmpty ||
          (kIsWeb && authDomain.isEmpty))) {
    throw StateError('Firebase Auth configuration is missing');
  }
  final app = Firebase.apps.isEmpty
      ? await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: apiKey,
            appId: appId,
            messagingSenderId: senderId,
            projectId: projectId,
            authDomain: kIsWeb ? authDomain : null,
          ),
        )
      : Firebase.app();
  return FirebaseAuthRepository(FirebaseAuth.instanceFor(app: app));
}, retry: (_, _) => null);

final signedInProvider = StreamProvider<bool>((ref) async* {
  final repository = await ref.watch(authRepositoryProvider.future);
  if (repository == null) {
    yield false;
    return;
  }
  yield* repository.signedIn;
}, retry: (_, _) => null);

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;
  Future<void>? _googleInitialization;

  @override
  Stream<bool> get signedIn =>
      _auth.authStateChanges().map((user) => user != null);

  @override
  AuthUser? get user {
    final current = _auth.currentUser;
    if (current == null) return null;
    String? fromProvider(String id, String? Function(UserInfo) pick) {
      for (final info in current.providerData) {
        if (info.providerId == id) return pick(info);
      }
      return null;
    }

    final google = fromProvider('google.com', (info) => info.uid);
    final phone = fromProvider('phone', (info) => info.uid);
    return (
      uid: current.uid,
      name: current.displayName ?? fromProvider('google.com', (i) => i.displayName),
      email: current.email ?? fromProvider('google.com', (i) => i.email),
      photoUrl: current.photoURL ?? fromProvider('google.com', (i) => i.photoURL),
      phone: current.phoneNumber,
      hasGoogle: google != null,
      hasPhone: phone != null,
    );
  }

  AuthFailure _failure(Object error) {
    if (error is AuthFailure) return error;
    if (error is TimeoutException) {
      return const AuthFailure(AuthFailureReason.network);
    }
    if (error is GoogleSignInException) {
      return AuthFailure(
        error.code == GoogleSignInExceptionCode.canceled
            ? AuthFailureReason.cancelled
            : AuthFailureReason.unknown,
      );
    }
    if (error is FirebaseAuthException) {
      return AuthFailure(switch (error.code) {
        'invalid-phone-number' || 'missing-phone-number' =>
          AuthFailureReason.invalidPhone,
        'too-many-requests' || 'quota-exceeded' =>
          AuthFailureReason.tooManyRequests,
        'invalid-verification-code' || 'missing-verification-code' =>
          AuthFailureReason.invalidCode,
        'session-expired' ||
        'code-expired' ||
        'invalid-verification-id' => AuthFailureReason.expiredCode,
        'credential-already-in-use' ||
        'account-exists-with-different-credential' ||
        'provider-already-linked' ||
        'email-already-in-use' => AuthFailureReason.accountConflict,
        'popup-closed-by-user' ||
        'cancelled-popup-request' ||
        'web-context-canceled' => AuthFailureReason.cancelled,
        'network-request-failed' => AuthFailureReason.network,
        _ => AuthFailureReason.unknown,
      });
    }
    return const AuthFailure(AuthFailureReason.unknown);
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      throw _failure(error);
    }
  }

  Future<AuthCredential> _googleCredential() async {
    const iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
    const serverClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
    final google = GoogleSignIn.instance;
    await (_googleInitialization ??= google.initialize(
      clientId: iosClientId.isEmpty ? null : iosClientId,
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    ));
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('Missing Google ID token');
    return GoogleAuthProvider.credential(idToken: token);
  }

  @override
  Future<void> signInWithGoogle() => _guard(() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    await _auth.signInWithCredential(await _googleCredential());
  });

  @override
  Future<void> linkGoogle() => _guard(() async {
    final current = _auth.currentUser;
    if (current == null) throw StateError('Not signed in');
    if (kIsWeb) {
      await current.linkWithPopup(GoogleAuthProvider());
    } else {
      await current.linkWithCredential(await _googleCredential());
    }
    await current.reload();
  });

  Future<void> _complete(AuthCredential credential, bool link) async {
    final current = _auth.currentUser;
    if (link) {
      if (current == null) throw StateError('Not signed in');
      await current.linkWithCredential(credential);
      await current.reload();
    } else {
      await _auth.signInWithCredential(credential);
    }
  }

  @override
  Future<PhoneChallenge?> sendCode(String number, {bool link = false}) =>
      _guard(() => _sendCode(number, link));

  Future<PhoneChallenge?> _sendCode(String number, bool link) async {
    if (kIsWeb) {
      final current = _auth.currentUser;
      final result = link && current != null
          ? await current.linkWithPhoneNumber(number)
          : await _auth.signInWithPhoneNumber(number);
      return (code) => _guard(() async {
        await result.confirm(code);
        if (link) await current?.reload();
      });
    }
    final pending = Completer<PhoneChallenge?>();
    var confirmingAutomatically = false;
    unawaited(
      _auth
          .verifyPhoneNumber(
            phoneNumber: number,
            timeout: const Duration(seconds: 60),
            verificationCompleted: (credential) async {
              if (pending.isCompleted || confirmingAutomatically) return;
              confirmingAutomatically = true;
              try {
                await _complete(credential, link);
                if (!pending.isCompleted) pending.complete(null);
              } catch (error, stack) {
                if (!pending.isCompleted) pending.completeError(error, stack);
              }
            },
            verificationFailed: (error) {
              if (!pending.isCompleted) pending.completeError(error);
            },
            codeSent: (verificationId, _) {
              if (pending.isCompleted || confirmingAutomatically) return;
              pending.complete(
                (code) => _guard(
                  () => _complete(
                    PhoneAuthProvider.credential(
                      verificationId: verificationId,
                      smsCode: code,
                    ),
                    link,
                  ),
                ),
              );
            },
            codeAutoRetrievalTimeout: (_) {
              if (!pending.isCompleted && !confirmingAutomatically) {
                pending.completeError(
                  TimeoutException('Phone verification timed out'),
                );
              }
            },
          )
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (!pending.isCompleted) pending.completeError(error, stack);
            },
          ),
    );
    return pending.future.timeout(
      const Duration(seconds: 75),
      onTimeout: () {
        if (!pending.isCompleted) pending.complete(null);
        throw TimeoutException('Phone verification timed out');
      },
    );
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleInitialization != null) await GoogleSignIn.instance.signOut();
  }
}
