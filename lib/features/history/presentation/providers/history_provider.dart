import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/features/verification/data/verification_cache_repository.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

class HistoryState {
  final List<VerificationDetail> items;
  final String? nextCursor;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final String searchQuery;
  final String? selectedVerdict;
  final String? selectedType;
  final String? selectedStatus;
  final DateTimeRange? dateRange;
  final String sortBy; // 'newest', 'oldest', 'confidence', 'claims'
  final bool isOffline;

  const HistoryState({
    this.items = const [],
    this.nextCursor,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.searchQuery = '',
    this.selectedVerdict,
    this.selectedType,
    this.selectedStatus,
    this.dateRange,
    this.sortBy = 'newest',
    this.isOffline = false,
  });

  HistoryState copyWith({
    List<VerificationDetail>? items,
    String? nextCursor,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    String? searchQuery,
    String? selectedVerdict,
    bool clearVerdict = false,
    String? selectedType,
    bool clearType = false,
    String? selectedStatus,
    bool clearStatus = false,
    DateTimeRange? dateRange,
    bool clearDateRange = false,
    String? sortBy,
    bool? isOffline,
  }) {
    return HistoryState(
      items: items ?? this.items,
      nextCursor: nextCursor ?? this.nextCursor,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: errorMessage,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedVerdict: clearVerdict ? null : (selectedVerdict ?? this.selectedVerdict),
      selectedType: clearType ? null : (selectedType ?? this.selectedType),
      selectedStatus: clearStatus ? null : (selectedStatus ?? this.selectedStatus),
      dateRange: clearDateRange ? null : (dateRange ?? this.dateRange),
      sortBy: sortBy ?? this.sortBy,
      isOffline: isOffline ?? this.isOffline,
    );
  }
}

class HistoryNotifier extends StateNotifier<HistoryState> {
  final VerificationRepository _repository;
  final VerificationCacheRepository _cacheRepository;
  final Ref _ref;

  HistoryNotifier({
    required VerificationRepository repository,
    required VerificationCacheRepository cacheRepository,
    required Ref ref,
  })  : _repository = repository,
        _cacheRepository = cacheRepository,
        _ref = ref,
        super(const HistoryState()) {
    loadInitial();
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final isOnline = _ref.read(isOnlineProvider);
    if (!isOnline) {
      _loadFromOfflineCache();
      return;
    }

    try {
      final fromStr = state.dateRange != null
          ? '${state.dateRange!.start.year.toString().padLeft(4, '0')}-${state.dateRange!.start.month.toString().padLeft(2, '0')}-${state.dateRange!.start.day.toString().padLeft(2, '0')}'
          : null;
      final toStr = state.dateRange != null
          ? '${state.dateRange!.end.add(const Duration(days: 1)).year.toString().padLeft(4, '0')}-${state.dateRange!.end.add(const Duration(days: 1)).month.toString().padLeft(2, '0')}-${state.dateRange!.end.add(const Duration(days: 1)).day.toString().padLeft(2, '0')}'
          : null;

      final res = await _repository.listVerificationsPaginated(
        limit: 20,
        q: state.searchQuery.isNotEmpty ? state.searchQuery : null,
        verdict: state.selectedVerdict,
        type: state.selectedType,
        status: state.selectedStatus,
        fromDate: fromStr,
        toDate: toStr,
      );

      var sortedList = List<VerificationDetail>.from(res.items);
      _applySort(sortedList);

      // Cache first page for offline viewing
      if (state.searchQuery.isEmpty &&
          state.selectedVerdict == null &&
          state.selectedType == null &&
          state.selectedStatus == null &&
          state.dateRange == null) {
        await _cacheRepository.cacheVerifications(res.items);
      }

      state = state.copyWith(
        items: sortedList,
        nextCursor: res.nextCursor,
        hasMore: res.hasMore,
        isLoading: false,
        isOffline: false,
      );
    } catch (e) {
      if (e is NetworkException) {
        _loadFromOfflineCache();
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: e.toString(),
        );
      }
    }
  }

  void _loadFromOfflineCache() {
    final cached = _cacheRepository.getCachedVerifications();
    var filtered = List<VerificationDetail>.from(cached);

    if (state.searchQuery.isNotEmpty) {
      final q = state.searchQuery.toLowerCase();
      filtered = filtered
          .where((e) =>
              e.text.toLowerCase().contains(q) ||
              (e.title?.toLowerCase().contains(q) ?? false))
          .toList();
    }
    if (state.selectedVerdict != null) {
      filtered = filtered
          .where((e) => (e.verdict ?? '').toUpperCase() == state.selectedVerdict!.toUpperCase())
          .toList();
    }

    _applySort(filtered);

    state = state.copyWith(
      items: filtered,
      nextCursor: null,
      hasMore: false,
      isLoading: false,
      isOffline: true,
      errorMessage: cached.isEmpty ? 'Offline: No cached verifications found.' : null,
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.nextCursor == null) return;

    state = state.copyWith(isLoadingMore: true);

    try {
      final fromStr = state.dateRange != null
          ? '${state.dateRange!.start.year.toString().padLeft(4, '0')}-${state.dateRange!.start.month.toString().padLeft(2, '0')}-${state.dateRange!.start.day.toString().padLeft(2, '0')}'
          : null;
      final toStr = state.dateRange != null
          ? '${state.dateRange!.end.add(const Duration(days: 1)).year.toString().padLeft(4, '0')}-${state.dateRange!.end.add(const Duration(days: 1)).month.toString().padLeft(2, '0')}-${state.dateRange!.end.add(const Duration(days: 1)).day.toString().padLeft(2, '0')}'
          : null;

      final res = await _repository.listVerificationsPaginated(
        limit: 20,
        cursor: state.nextCursor,
        q: state.searchQuery.isNotEmpty ? state.searchQuery : null,
        verdict: state.selectedVerdict,
        type: state.selectedType,
        status: state.selectedStatus,
        fromDate: fromStr,
        toDate: toStr,
      );

      final combined = [...state.items, ...res.items];
      _applySort(combined);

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

  void setVerdictFilter(String? verdict) {
    if (state.selectedVerdict == verdict) return;
    state = state.copyWith(selectedVerdict: verdict, clearVerdict: verdict == null);
    loadInitial();
  }

  void setTypeFilter(String? type) {
    if (state.selectedType == type) return;
    state = state.copyWith(selectedType: type, clearType: type == null);
    loadInitial();
  }

  void setStatusFilter(String? status) {
    if (state.selectedStatus == status) return;
    state = state.copyWith(selectedStatus: status, clearStatus: status == null);
    loadInitial();
  }

  void setDateRange(DateTimeRange? range) {
    state = state.copyWith(dateRange: range, clearDateRange: range == null);
    loadInitial();
  }

  void setSortBy(String sort) {
    if (state.sortBy == sort) return;
    state = state.copyWith(sortBy: sort);
    final sorted = List<VerificationDetail>.from(state.items);
    _applySort(sorted);
    state = state.copyWith(items: sorted);
  }

  void _applySort(List<VerificationDetail> list) {
    switch (state.sortBy) {
      case 'oldest':
        list.sort((a, b) => (a.createdAt ?? '').compareTo(b.createdAt ?? ''));
        break;
      case 'confidence':
        list.sort((a, b) => (b.confidenceScore ?? 0.0).compareTo(a.confidenceScore ?? 0.0));
        break;
      case 'claims':
        list.sort((a, b) => b.claimCount.compareTo(a.claimCount));
        break;
      case 'newest':
      default:
        list.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
        break;
    }
  }

  Future<bool> toggleSave(String id) async {
    final index = state.items.indexWhere((e) => e.id == id);
    if (index == -1) return false;

    final current = state.items[index];
    final targetSaved = !current.saved;

    // Optimistic update
    final updatedList = List<VerificationDetail>.from(state.items);
    updatedList[index] = current.copyWith(saved: targetSaved);
    state = state.copyWith(items: updatedList);

    try {
      final success = await _repository.toggleSaveVerification(id, targetSaved);
      if (!success) {
        // Rollback
        updatedList[index] = current;
        state = state.copyWith(items: updatedList);
        return false;
      }
      return true;
    } catch (_) {
      // Rollback
      updatedList[index] = current;
      state = state.copyWith(items: updatedList);
      return false;
    }
  }

  Future<bool> deleteVerification(String id) async {
    final index = state.items.indexWhere((e) => e.id == id);
    if (index == -1) return false;

    final removedItem = state.items[index];

    // Optimistic delete
    final updatedList = List<VerificationDetail>.from(state.items)..removeAt(index);
    state = state.copyWith(items: updatedList);

    try {
      final success = await _repository.deleteVerification(id);
      if (!success) {
        // Rollback
        final rollbackList = List<VerificationDetail>.from(state.items)..insert(index, removedItem);
        state = state.copyWith(items: rollbackList);
        return false;
      }
      return true;
    } catch (_) {
      // Rollback
      final rollbackList = List<VerificationDetail>.from(state.items)..insert(index, removedItem);
      state = state.copyWith(items: rollbackList);
      return false;
    }
  }
}

final historyNotifierProvider =
    StateNotifierProvider.autoDispose<HistoryNotifier, HistoryState>((ref) {
  final repo = ref.watch(verificationRepositoryProvider);
  final cacheRepo = ref.watch(verificationCacheRepositoryProvider);
  return HistoryNotifier(repository: repo, cacheRepository: cacheRepo, ref: ref);
});
