import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/features/auth/data/repositories/auth_repository.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';

final authRepositoryProvider = Provider<BaseAuthRepository>((ref) {
  return FirebaseAuthRepository();
});

class SignUpResult {
  final bool success;
  final bool syncPending;
  final String? errorMessage;

  const SignUpResult({
    required this.success,
    this.syncPending = false,
    this.errorMessage,
  });
}

class AuthNotifier extends StateNotifier<AuthState> {
  final BaseAuthRepository _repository;
  StreamSubscription<AuthUser?>? _sub;

  AuthNotifier(this._repository) : super(const AuthState()) {
    _init();
  }

  void _init() {
    final user = _repository.currentUser;
    if (user != null) {
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } else {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }

    _sub = _repository.authStateChanges.listen((user) {
      if (user != null) {
        state = AuthState(status: AuthStatus.authenticated, user: user);
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    });
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }

  Future<bool> signIn(String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final user = await _repository.signInWithEmailAndPassword(email, password);
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } on AuthException catch (e) {
      state = AuthState(status: AuthStatus.error, errorMessage: e.message);
      return false;
    } catch (e) {
      state = AuthState(status: AuthStatus.error, errorMessage: e.toString());
      return false;
    }
  }

  Future<SignUpResult> signUpWithDetails({
    required String name,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final user = await _repository.signUpWithEmailAndPassword(
        name: name,
        email: email,
        password: password,
      );
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return SignUpResult(
        success: true,
        syncPending: _repository.lastRegisterSyncFailed,
      );
    } on AuthException catch (e) {
      state = AuthState(status: AuthStatus.error, errorMessage: e.message);
      return SignUpResult(success: false, errorMessage: e.message);
    } catch (e) {
      state = AuthState(status: AuthStatus.error, errorMessage: e.toString());
      return SignUpResult(success: false, errorMessage: e.toString());
    }
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final result = await signUpWithDetails(
      name: name,
      email: email,
      password: password,
    );
    return result.success;
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      await _repository.sendPasswordResetEmail(email);
      state = state.copyWith(status: AuthStatus.unauthenticated);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(status: AuthStatus.error, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(status: AuthStatus.error, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      await _repository.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      state = state.copyWith(status: AuthStatus.authenticated);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(status: AuthStatus.error, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(status: AuthStatus.error, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> updateDisplayName(String name) async {
    try {
      await _repository.updateDisplayName(name);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> updateEmail(String newEmail) async {
    try {
      await _repository.updateEmail(newEmail);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> sendEmailVerification() async {
    try {
      await _repository.sendEmailVerification();
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> checkEmailVerification() async {
    final refreshedUser = await _repository.reloadUser();
    if (refreshedUser != null) {
      state = AuthState(status: AuthStatus.authenticated, user: refreshedUser);
      return refreshedUser.isEmailVerified;
    }
    return false;
  }

  Future<void> signOut() async {
    await _repository.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthNotifier(repository);
});

final currentUserProvider = Provider<AuthUser?>((ref) {
  return ref.watch(authNotifierProvider).user;
});
