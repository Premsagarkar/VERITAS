import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/features/admin/data/admin_remote_data_source.dart';
import 'package:veritas/features/admin/data/admin_repository.dart';
import 'package:veritas/features/admin/domain/models/admin_metrics.dart';

final adminRepositoryProvider = Provider<BaseAdminRepository>((ref) {
  return AdminRepository(remoteDataSource: AdminRemoteDataSource());
});

final adminMetricsProvider =
    FutureProvider.autoDispose<AdminMetrics>((ref) async {
  final repo = ref.watch(adminRepositoryProvider);
  return repo.getMetrics();
});

class AdminState {
  final bool isLoading;
  final AdminMetrics? metrics;
  final String? errorMessage;

  const AdminState({
    this.isLoading = false,
    this.metrics,
    this.errorMessage,
  });

  AdminState copyWith({
    bool? isLoading,
    AdminMetrics? metrics,
    String? errorMessage,
  }) {
    return AdminState(
      isLoading: isLoading ?? this.isLoading,
      metrics: metrics ?? this.metrics,
      errorMessage: errorMessage,
    );
  }
}

class AdminNotifier extends StateNotifier<AdminState> {
  final BaseAdminRepository _repository;

  AdminNotifier(this._repository) : super(const AdminState()) {
    loadMetrics();
  }

  Future<void> loadMetrics() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final metrics = await _repository.getMetrics();
      state = state.copyWith(isLoading: false, metrics: metrics);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  Future<void> refresh() => loadMetrics();
}

final adminNotifierProvider =
    StateNotifierProvider.autoDispose<AdminNotifier, AdminState>((ref) {
  final repo = ref.watch(adminRepositoryProvider);
  return AdminNotifier(repo);
});
