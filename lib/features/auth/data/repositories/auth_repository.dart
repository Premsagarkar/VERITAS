import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/domain/models/user_profile.dart';
import 'package:veritas/features/auth/utils/auth_error_mapper.dart';

abstract class BaseAuthRepository {
  AuthUser? get currentUser;
  Stream<AuthUser?> get authStateChanges;
  bool get lastRegisterSyncFailed => false;
  Future<AuthUser> signInWithEmailAndPassword(String email, String password);
  Future<AuthUser> signUpWithEmailAndPassword({
    required String name,
    required String email,
    required String password,
  });
  Future<void> sendEmailVerification();
  Future<AuthUser?> reloadUser();
  Future<void> sendPasswordResetEmail(String email);
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> updateEmail(String newEmail);
  Future<void> updateDisplayName(String name);
  Future<void> updatePhotoUrl(String photoUrl);
  Future<UserProfile?> getUserProfile(String userId);
  Stream<UserProfile?> streamUserProfile(String userId);
  Future<void> updateUserProfile(UserProfile profile);
  Future<void> signOut();
}

class FirebaseAuthRepository implements BaseAuthRepository {
  fb.FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;
  DioClient? _dioClient;
  bool _lastRegisterSyncFailed = false;
  final StreamController<AuthUser?> _authStateController =
      StreamController<AuthUser?>.broadcast();

  @override
  bool get lastRegisterSyncFailed => _lastRegisterSyncFailed;

  FirebaseAuthRepository({
    fb.FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    DioClient? dioClient,
  }) {
    try {
      _auth = auth ?? fb.FirebaseAuth.instance;
      _firestore = firestore ?? FirebaseFirestore.instance;
      _dioClient = dioClient;
      _auth?.authStateChanges().listen((fbUser) {
        _authStateController.add(_mapFirebaseUser(fbUser));
        if (fbUser != null) {
          _selfHeal(fbUser);
        }
      });
    } catch (e) {
      debugPrint("FirebaseAuth/Firestore not initialized: $e");
    }
  }

  DioClient get _client => _dioClient ?? DioClient();

  AuthUser? _mapFirebaseUser(fb.User? user) {
    if (user == null) return null;
    return AuthUser(
      id: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      isEmailVerified: user.emailVerified,
    );
  }

  Future<void> _selfHeal(fb.User fbUser) async {
    // 1. Ensure Firestore users/{uid} document exists, or create it, and update lastLogin
    try {
      if (_firestore != null) {
        final docRef = _firestore!.collection('users').doc(fbUser.uid);
        final docSnap = await docRef.get();
        if (!docSnap.exists || docSnap.data() == null) {
          await docRef.set({
            'userId': fbUser.uid,
            'name': fbUser.displayName ?? '',
            'email': fbUser.email ?? '',
            'photo': fbUser.photoURL,
            'createdAt': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),
            'preferences': <String, dynamic>{},
            'theme': 'system',
            'notificationSettings': const NotificationSettings().toMap(),
          });
        } else {
          await docRef.set({
            'lastLogin': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }
    } catch (e) {
      debugPrint('Self-heal Firestore failed: $e');
    }

    // 2. Ensure FastAPI backend user row exists (idempotent call)
    try {
      final token = await fbUser.getIdToken();
      await _client.dio.post(
        '/api/v1/profile/register',
        data: {'display_name': fbUser.displayName},
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
    } catch (e) {
      debugPrint('Self-heal backend sync failed: $e');
    }
  }

  @override
  AuthUser? get currentUser {
    try {
      final user = _auth?.currentUser;
      return _mapFirebaseUser(user);
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<AuthUser?> get authStateChanges => _authStateController.stream;

  @override
  Future<AuthUser> signInWithEmailAndPassword(
      String email, String password) async {
    try {
      if (_auth == null) {
        throw AuthException('Firebase Auth is not initialized');
      }
      final cred = await _auth!.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fbUser = cred.user;
      final user = _mapFirebaseUser(fbUser);
      if (user == null || fbUser == null) {
        throw AuthException('User not found after sign in');
      }

      // Self-heal records: update lastLogin, create Firestore/backend rows if missing
      await _selfHeal(fbUser);

      return user;
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<AuthUser> signUpWithEmailAndPassword({
    required String name,
    required String email,
    required String password,
  }) async {
    _lastRegisterSyncFailed = false;
    try {
      if (_auth == null) {
        throw AuthException('Firebase Auth is not initialized');
      }
      final cred = await _auth!.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fbUser = cred.user;
      if (fbUser == null) {
        throw AuthException('Failed to create user');
      }

      // Step b: updateDisplayName
      try {
        await fbUser.updateDisplayName(name.trim());
      } catch (e) {
        debugPrint('Failed to update display name: $e');
      }

      bool syncFailed = false;

      // Step c: Write Firestore users/{uid}
      try {
        if (_firestore != null) {
          await _firestore!.collection('users').doc(fbUser.uid).set({
            'userId': fbUser.uid,
            'name': name.trim(),
            'email': email.trim(),
            'photo': null,
            'createdAt': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),
            'preferences': <String, dynamic>{},
            'theme': 'system',
            'notificationSettings': const NotificationSettings().toMap(),
          });
        }
      } catch (e) {
        debugPrint('Firestore profile creation notice: $e');
        syncFailed = true;
      }

      // Step d: Call backend with fresh ID token (POST /api/v1/profile/register)
      try {
        final token = await fbUser.getIdToken(true);
        await _client.dio.post(
          '/api/v1/profile/register',
          data: {'display_name': name.trim()},
          options: Options(
            headers: {'Authorization': 'Bearer $token'},
          ),
        );
      } catch (e) {
        debugPrint('Backend registration sync notice: $e');
        syncFailed = true;
      }

      _lastRegisterSyncFailed = syncFailed;

      final user = AuthUser(
        id: fbUser.uid,
        email: fbUser.email ?? email.trim(),
        displayName: name.trim(),
        isEmailVerified: fbUser.emailVerified,
      );

      return user;
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _auth?.currentUser;
      if (user == null) {
        throw AuthException('No user currently signed in');
      }
      await user.sendEmailVerification();
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<AuthUser?> reloadUser() async {
    try {
      final user = _auth?.currentUser;
      if (user != null) {
        await user.reload();
        // Force refresh ID token to get updated emailVerified claim
        await user.getIdToken(true);
      }
      final mappedUser = _mapFirebaseUser(_auth?.currentUser);
      _authStateController.add(mappedUser);
      return mappedUser;
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      return currentUser;
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      if (_auth == null) {
        throw AuthException('Firebase Auth is not initialized');
      }
      await _auth!.sendPasswordResetEmail(email: email.trim());

      // Public audit log to backend
      try {
        await _client.dio.post(
          '/api/v1/audit/public',
          data: {
            'event': 'password_reset_requested',
            'metadata': {'email_prefix': email.trim().split('@').first},
          },
        );
      } catch (e) {
        debugPrint('Backend audit log notice for password reset: $e');
      }
    } on fb.FirebaseAuthException catch (e) {
      // Avoid account enumeration: treat user-not-found as successful neutral message
      if (e.code == 'user-not-found') {
        return;
      }
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }


  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _auth?.currentUser;
      if (user == null || user.email == null) {
        throw AuthException('No active user found');
      }

      // Re-authenticate first
      final cred = fb.EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);

      // Update password
      await user.updatePassword(newPassword);
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<void> updateEmail(String newEmail) async {
    try {
      final user = _auth?.currentUser;
      if (user == null) {
        throw AuthException('No active user found');
      }
      await user.verifyBeforeUpdateEmail(newEmail.trim());
      await user.reload();
      _authStateController.add(_mapFirebaseUser(_auth?.currentUser));
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<void> updateDisplayName(String name) async {
    try {
      final user = _auth?.currentUser;
      if (user == null) {
        throw AuthException('No active user found');
      }
      await user.updateDisplayName(name.trim());
      if (_firestore != null) {
        await _firestore!.collection('users').doc(user.uid).set({
          'name': name.trim(),
        }, SetOptions(merge: true));
      }
      await user.reload();
      _authStateController.add(_mapFirebaseUser(_auth?.currentUser));
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<void> updatePhotoUrl(String photoUrl) async {
    try {
      final user = _auth?.currentUser;
      if (user == null) {
        throw AuthException('No active user found');
      }
      await user.updatePhotoURL(photoUrl.trim());
      if (_firestore != null) {
        await _firestore!.collection('users').doc(user.uid).set({
          'photo': photoUrl.trim(),
        }, SetOptions(merge: true));
      }
      await user.reload();
      _authStateController.add(_mapFirebaseUser(_auth?.currentUser));
    } on fb.FirebaseAuthException catch (e) {
      final message = AuthErrorMapper.mapErrorCode(e.code, e.message);
      throw AuthException(message, e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  @override
  Future<UserProfile?> getUserProfile(String userId) async {
    try {
      if (_firestore == null) return null;
      final doc = await _firestore!.collection('users').doc(userId).get();
      if (!doc.exists || doc.data() == null) {
        // Fallback default
        final user = currentUser;
        if (user != null && user.id == userId) {
          final now = DateTime.now().toIso8601String();
          return UserProfile(
            userId: user.id,
            name: user.displayName ?? '',
            email: user.email,
            createdAt: now,
            lastLogin: now,
          );
        }
        return null;
      }
      return UserProfile.fromMap(doc.data()!, doc.id);
    } catch (e) {
      debugPrint('Error getting user profile: $e');
      return null;
    }
  }

  @override
  Stream<UserProfile?> streamUserProfile(String userId) {
    if (_firestore == null) {
      return Stream.value(null);
    }
    return _firestore!.collection('users').doc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        final user = currentUser;
        if (user != null && user.id == userId) {
          final now = DateTime.now().toIso8601String();
          return UserProfile(
            userId: user.id,
            name: user.displayName ?? '',
            email: user.email,
            createdAt: now,
            lastLogin: now,
          );
        }
        return null;
      }
      return UserProfile.fromMap(doc.data()!, doc.id);
    });
  }

  @override
  Future<void> updateUserProfile(UserProfile profile) async {
    try {
      if (_firestore != null) {
        await _firestore!
            .collection('users')
            .doc(profile.userId)
            .set(profile.toMap(), SetOptions(merge: true));
      }
    } catch (e) {
      throw ServerException('Failed to update profile: $e');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth?.signOut();
      _authStateController.add(null);
    } catch (e) {
      throw AuthException('Sign out failed: $e');
    }
  }
}
