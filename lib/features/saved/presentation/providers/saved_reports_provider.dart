import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

class SavedReportsState {
  final List<VerificationDetail> items;
  final String? nextCursor;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final String searchQuery;

  const SavedReportsState({
    this.items = const [],
    this.nextCursor,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.searchQuery = '',
  });

  SavedReportsState copyWith({
    List<VerificationDetail>? items,
    String? nextCursor,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    String? searchQuery,
  }) {
    return SavedReportsState(
      items: items ?? this.items,
      nextCursor: nextCursor ?? this.nextCursor,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: errorMessage,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class SavedReportsNotifier extends StateNotifier<SavedReportsState> {
  final VerificationRepository _repository;

  SavedReportsNotifier({
    required VerificationRepository repository,
  })  : _repository = repository,
        super(const SavedReportsState()) {
    loadInitial();
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final res = await _repository.listSavedVerificationsPaginated(limit: 20);

      var list = List<VerificationDetail>.from(res.items);
      if (state.searchQuery.isNotEmpty) {
        final q = state.searchQuery.toLowerCase();
        list = list
            .where((e) =>
                e.text.toLowerCase().contains(q) ||
                (e.title?.toLowerCase().contains(q) ?? false))
            .toList();
      }

      state = state.copyWith(
        items: list,
        nextCursor: res.nextCursor,
        hasMore: res.hasMore,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is AppException ? e.message : e.toString(),
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.nextCursor == null) return;

    state = state.copyWith(isLoadingMore: true);

    try {
      final res = await _repository.listSavedVerificationsPaginated(
        limit: 20,
        cursor: state.nextCursor,
      );

      final combined = [...state.items, ...res.items];
      state = state.copyWith(
        items: combined,
        nextCursor: res.nextCursor,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void setSearchQuery(String q) {
    if (state.searchQuery == q) return;
    state = state.copyWith(searchQuery: q);
    loadInitial();
  }

  Future<bool> unSave(String id) async {
    final index = state.items.indexWhere((e) => e.id == id);
    if (index == -1) return false;

    final removed = state.items[index];

    // Optimistic removal from saved list
    final updated = List<VerificationDetail>.from(state.items)..removeAt(index);
    state = state.copyWith(items: updated);

    try {
      final success = await _repository.toggleSaveVerification(id, false);
      if (!success) {
        // Rollback
        final rollback = List<VerificationDetail>.from(state.items)..insert(index, removed);
        state = state.copyWith(items: rollback);
        return false;
      }
      return true;
    } catch (_) {
      final rollback = List<VerificationDetail>.from(state.items)..insert(index, removed);
      state = state.copyWith(items: rollback);
      return false;
    }
  }
}

final savedReportsNotifierProvider =
    StateNotifierProvider.autoDispose<SavedReportsNotifier, SavedReportsState>((ref) {
  final repo = ref.watch(verificationRepositoryProvider);
  return SavedReportsNotifier(repository: repo);
});
