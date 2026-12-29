import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/features/auth/domain/models/user_profile.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';

final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return Stream.value(null);
  }
  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.streamUserProfile(user.id);
});
