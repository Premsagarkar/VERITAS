import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/routing/app_router.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/auth/data/repositories/auth_repository.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/auth/domain/models/user_profile.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/settings/data/repositories/settings_repository.dart';
import 'package:veritas/features/settings/presentation/providers/settings_provider.dart';

class MockAuthRepository implements BaseAuthRepository {
  AuthUser? _currentUser;
  UserProfile? _userProfile;
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  final StreamController<UserProfile?> _profileController =
      StreamController<UserProfile?>.broadcast();

  bool shouldThrowErrorOnSignIn = false;
  bool shouldThrowErrorOnSignUp = false;
  bool shouldThrowErrorOnReset = false;
  String errorMessage = 'Mock Auth Error';

  MockAuthRepository({
    AuthUser? initialUser,
    UserProfile? initialProfile,
  })  : _currentUser = initialUser,
        _userProfile = initialProfile {
    if (initialUser != null && _userProfile == null) {
      _userProfile = UserProfile(
        userId: initialUser.id,
        name: initialUser.displayName ?? 'Test User',
        email: initialUser.email,
        createdAt: DateTime.now().toIso8601String(),
        lastLogin: DateTime.now().toIso8601String(),
        isAdmin: initialUser.isAdmin,
      );
    }
  }

  void setCurrentUser(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
    if (user != null) {
      _userProfile = UserProfile(
        userId: user.id,
        name: user.displayName ?? 'Test User',
        email: user.email,
        createdAt: DateTime.now().toIso8601String(),
        lastLogin: DateTime.now().toIso8601String(),
        isAdmin: user.isAdmin,
      );
      _profileController.add(_userProfile);
    }
  }

  void setUserProfile(UserProfile profile) {
    _userProfile = profile;
    _profileController.add(profile);
  }

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  Future<AuthUser> signInWithEmailAndPassword(String email, String password) async {
    if (shouldThrowErrorOnSignIn) {
      throw AuthException(errorMessage);
    }
    final user = AuthUser(
      id: 'mock-1',
      email: email,
      displayName: 'Test User',
      isEmailVerified: true,
    );
    setCurrentUser(user);
    return user;
  }

  int sendEmailVerificationCallCount = 0;
  bool shouldFailSyncOnRegister = false;

  @override
  bool get lastRegisterSyncFailed => shouldFailSyncOnRegister;

  @override
  Future<AuthUser> signUpWithEmailAndPassword({
    required String name,
    required String email,
    required String password,
  }) async {
    if (shouldThrowErrorOnSignUp) {
      throw AuthException(errorMessage);
    }
    final user = AuthUser(
      id: 'mock-2',
      email: email,
      displayName: name,
      isEmailVerified: false,
    );
    setCurrentUser(user);
    return user;
  }

  @override
  Future<void> sendEmailVerification() async {
    sendEmailVerificationCallCount++;
  }

  @override
  Future<AuthUser?> reloadUser() async {
    return _currentUser;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    if (shouldThrowErrorOnReset || shouldThrowErrorOnSignIn) {
      throw AuthException(errorMessage);
    }
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword == 'wrongpassword') {
      throw AuthException('Incorrect password');
    }
  }

  @override
  Future<void> updateEmail(String newEmail) async {
    if (_currentUser != null) {
      final updated = _currentUser!.copyWith(email: newEmail);
      setCurrentUser(updated);
    }
  }

  @override
  Future<void> updateDisplayName(String name) async {
    if (_currentUser != null) {
      final updated = _currentUser!.copyWith(displayName: name);
      setCurrentUser(updated);
    }
    if (_userProfile != null) {
      final updatedProfile = _userProfile!.copyWith(name: name);
      setUserProfile(updatedProfile);
    }
  }

  @override
  Future<void> updatePhotoUrl(String photoUrl) async {}

  @override
  Future<UserProfile?> getUserProfile(String userId) async {
    return _userProfile;
  }

  @override
  Stream<UserProfile?> streamUserProfile(String userId) async* {
    yield _userProfile ??
        UserProfile(
          userId: userId,
          name: _currentUser?.displayName ?? 'Test User',
          email: _currentUser?.email ?? 'test@veritas.ai',
          createdAt: DateTime.now().toIso8601String(),
          lastLogin: DateTime.now().toIso8601String(),
        );
    yield* _profileController.stream;
  }

  @override
  Future<void> updateUserProfile(UserProfile profile) async {
    setUserProfile(profile);
  }

  @override
  Future<void> signOut() async {
    setCurrentUser(null);
  }
}

Widget createTestWidget({
  required SharedPreferences prefs,
  BaseAuthRepository? authRepo,
  List<Override> overrides = const [],
  Widget? child,
  String? initialLocation,
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
      if (authRepo != null) authRepositoryProvider.overrideWithValue(authRepo),
      if (initialLocation != null)
        routerInitialLocationProvider.overrideWithValue(initialLocation),
      ...overrides,
    ],
    child: child ?? const VeritasTestApp(),
  );
}

class VeritasTestApp extends ConsumerWidget {
  const VeritasTestApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
