import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/features/verification/data/verification_remote_data_source.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

abstract class VerificationRepository {
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  });

  Future<VerificationSubmissionResponse> uploadDocument({
    required String filename,
    required List<int> bytes,
    String? title,
    String? context,
  });

  Future<ScreenshotOcrResult> extractScreenshotOcr({
    required String filename,
    required List<int> bytes,
  });

  Future<CitationVerificationResult> verifyCitation({
    required String claim,
    required String citation,
    String? context,
  });

  Future<bool> registerNotificationToken(String token);

  Future<bool> sendTestNotification();

  Future<Map<String, dynamic>> exportMyData();

  Future<bool> deleteAccountAndPurgeData();

  Future<VerificationDetail> getVerification(String id);

  Future<PaginatedVerifications> listVerificationsPaginated({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? type,
    String? status,
    String? fromDate,
    String? toDate,
  });

  Future<PaginatedVerifications> listSavedVerificationsPaginated({
    int limit = 20,
    String? cursor,
  });

  Future<UserAnalytics> getMyAnalytics();

  Future<List<VerificationDetail>> listVerifications({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? status,
  });

  Future<List<VerificationDetail>> listSavedVerifications({
    int limit = 20,
    String? cursor,
  });

  Future<bool> deleteVerification(String id);

  Future<bool> toggleSaveVerification(String id, bool save);

  Future<List<ClaimModel>> listClaims(String verificationId);

  Future<List<SourceModel>> listSources(String verificationId, {int limit = 10, String? cursor});

  Future<JobProgress> getJobStatus(String jobId);

  Stream<JobProgress> watchJobStatus(String jobId);
}

class VerificationRepositoryImpl implements VerificationRepository {
  final VerificationRemoteDataSource _remoteDataSource;

  VerificationRepositoryImpl({required VerificationRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  }) {
    return _remoteDataSource.submitVerification(
      text: text,
      title: title,
      context: context,
      type: type,
    );
  }

  @override
  Future<VerificationSubmissionResponse> uploadDocument({
    required String filename,
    required List<int> bytes,
    String? title,
    String? context,
  }) {
    return _remoteDataSource.uploadDocument(
      filename: filename,
      bytes: bytes,
      title: title,
      context: context,
    );
  }

  @override
  Future<ScreenshotOcrResult> extractScreenshotOcr({
    required String filename,
    required List<int> bytes,
  }) {
    return _remoteDataSource.extractScreenshotOcr(
      filename: filename,
      bytes: bytes,
    );
  }

  @override
  Future<CitationVerificationResult> verifyCitation({
    required String claim,
    required String citation,
    String? context,
  }) {
    return _remoteDataSource.verifyCitation(
      claim: claim,
      citation: citation,
      context: context,
    );
  }

  @override
  Future<bool> registerNotificationToken(String token) {
    return _remoteDataSource.registerNotificationToken(token);
  }

  @override
  Future<bool> sendTestNotification() {
    return _remoteDataSource.sendTestNotification();
  }

  @override
  Future<Map<String, dynamic>> exportMyData() {
    return _remoteDataSource.exportMyData();
  }

  @override
  Future<bool> deleteAccountAndPurgeData() {
    return _remoteDataSource.deleteAccountAndPurgeData();
  }

  @override
  Future<VerificationDetail> getVerification(String id) {
    return _remoteDataSource.getVerification(id);
  }

  @override
  Future<PaginatedVerifications> listVerificationsPaginated({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? type,
    String? status,
    String? fromDate,
    String? toDate,
  }) {
    return _remoteDataSource.listVerificationsPaginated(
      limit: limit,
      cursor: cursor,
      q: q,
      verdict: verdict,
      type: type,
      status: status,
      fromDate: fromDate,
      toDate: toDate,
    );
  }

  @override
  Future<PaginatedVerifications> listSavedVerificationsPaginated({
    int limit = 20,
    String? cursor,
  }) {
    return _remoteDataSource.listSavedVerificationsPaginated(limit: limit, cursor: cursor);
  }

  @override
  Future<UserAnalytics> getMyAnalytics() {
    return _remoteDataSource.getMyAnalytics();
  }

  @override
  Future<List<VerificationDetail>> listVerifications({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? status,
  }) async {
    final paginated = await _remoteDataSource.listVerificationsPaginated(
      limit: limit,
      cursor: cursor,
      q: q,
      verdict: verdict,
      status: status,
    );
    return paginated.items;
  }

  @override
  Future<List<VerificationDetail>> listSavedVerifications({
    int limit = 20,
    String? cursor,
  }) async {
    final paginated = await _remoteDataSource.listSavedVerificationsPaginated(
      limit: limit,
      cursor: cursor,
    );
    return paginated.items;
  }

  @override
  Future<bool> deleteVerification(String id) {
    return _remoteDataSource.deleteVerification(id);
  }

  @override
  Future<bool> toggleSaveVerification(String id, bool save) {
    return _remoteDataSource.saveVerification(id, save);
  }

  @override
  Future<List<ClaimModel>> listClaims(String verificationId) {
    return _remoteDataSource.listClaims(verificationId);
  }

  @override
  Future<List<SourceModel>> listSources(String verificationId, {int limit = 10, String? cursor}) {
    return _remoteDataSource.listSources(verificationId, limit: limit, cursor: cursor);
  }

  @override
  Future<JobProgress> getJobStatus(String jobId) {
    return _remoteDataSource.getJobStatus(jobId);
  }

  @override
  Stream<JobProgress> watchJobStatus(String jobId) {
    return _remoteDataSource.watchJobStatus(jobId);
  }
}

// ---------------------------------------------------------------------------
// Riverpod Providers
// ---------------------------------------------------------------------------

final verificationRemoteDataSourceProvider = Provider<VerificationRemoteDataSource>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return VerificationRemoteDataSourceImpl(dioClient: dioClient);
});

final verificationRepositoryProvider = Provider<VerificationRepository>((ref) {
  final remoteDataSource = ref.watch(verificationRemoteDataSourceProvider);
  return VerificationRepositoryImpl(remoteDataSource: remoteDataSource);
});

final recentVerificationsProvider = FutureProvider.autoDispose<List<VerificationDetail>>((ref) async {
  final repo = ref.watch(verificationRepositoryProvider);
  return repo.listVerifications(limit: 10);
});

final userAnalyticsProvider = FutureProvider.autoDispose<UserAnalytics>((ref) async {
  final repo = ref.watch(verificationRepositoryProvider);
  return repo.getMyAnalytics();
});

final verificationDetailProvider =
    FutureProvider.autoDispose.family<VerificationDetail, String>((ref, id) async {
  final repo = ref.watch(verificationRepositoryProvider);
  return repo.getVerification(id);
});

final jobProgressStreamProvider =
    StreamProvider.autoDispose.family<JobProgress, String>((ref, jobId) {
  final repo = ref.watch(verificationRepositoryProvider);
  return repo.watchJobStatus(jobId);
});
