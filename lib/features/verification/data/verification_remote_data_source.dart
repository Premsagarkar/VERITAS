import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

abstract class VerificationRemoteDataSource {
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

  Future<bool> deleteVerification(String id);

  Future<bool> saveVerification(String id, bool save);

  Future<List<ClaimModel>> listClaims(String verificationId);

  Future<List<SourceModel>> listSources(String verificationId, {int limit = 10, String? cursor});

  Future<JobProgress> getJobStatus(String jobId);

  Stream<JobProgress> watchJobStatus(String jobId);
}

class VerificationRemoteDataSourceImpl implements VerificationRemoteDataSource {
  final DioClient _dioClient;
  final FirebaseFirestore? _firestore;

  VerificationRemoteDataSourceImpl({
    required DioClient dioClient,
    FirebaseFirestore? firestore,
  })  : _dioClient = dioClient,
        _firestore = firestore ?? _safeFirestore();

  static FirebaseFirestore? _safeFirestore() {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  }) async {
    try {
      final response = await _dioClient.dio.post(
        '/api/v1/verifications',
        data: {
          'text': text,
          'type': type,
          if (title != null && title.isNotEmpty) 'title': title,
          if (context != null && context.isNotEmpty) 'context': context,
        },
      );
      return VerificationSubmissionResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to submit verification');
    }
  }

  @override
  Future<VerificationSubmissionResponse> uploadDocument({
    required String filename,
    required List<int> bytes,
    String? title,
    String? context,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        if (title != null && title.isNotEmpty) 'title': title,
        if (context != null && context.isNotEmpty) 'context': context,
      });

      final response = await _dioClient.dio.post(
        '/api/v1/documents',
        data: formData,
      );
      return VerificationSubmissionResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to upload document');
    }
  }

  @override
  Future<ScreenshotOcrResult> extractScreenshotOcr({
    required String filename,
    required List<int> bytes,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });

      final response = await _dioClient.dio.post(
        '/api/v1/screenshots/ocr',
        data: formData,
      );
      return ScreenshotOcrResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to extract text from screenshot');
    }
  }

  @override
  Future<CitationVerificationResult> verifyCitation({
    required String claim,
    required String citation,
    String? context,
  }) async {
    try {
      final response = await _dioClient.dio.post(
        '/api/v1/citations/verify',
        data: {
          'claim': claim,
          'citation': citation,
          if (context != null && context.isNotEmpty) 'context': context,
        },
      );
      return CitationVerificationResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to verify citation');
    }
  }

  @override
  Future<bool> registerNotificationToken(String token) async {
    try {
      final response = await _dioClient.dio.post(
        '/api/v1/notifications/token',
        data: {'token': token, 'deviceType': 'android', 'appVersion': '1.0.0'},
      );
      return response.data['success'] == true;
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to register notification token');
    }
  }

  @override
  Future<bool> sendTestNotification() async {
    try {
      final response = await _dioClient.dio.post('/api/v1/notifications/test');
      return response.data['success'] == true;
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to send test notification');
    }
  }

  @override
  Future<Map<String, dynamic>> exportMyData() async {
    try {
      final response = await _dioClient.dio.get('/api/v1/users/me/export');
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to export user data');
    }
  }

  @override
  Future<bool> deleteAccountAndPurgeData() async {
    try {
      final response = await _dioClient.dio.delete('/api/v1/users/me');
      return response.data['success'] == true;
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to delete account data');
    }
  }

  @override
  Future<VerificationDetail> getVerification(String id) async {
    try {
      final response = await _dioClient.dio.get('/api/v1/verifications/$id');
      return VerificationDetail.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to get verification details');
    }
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
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'limit': limit,
        if (cursor != null) 'cursor': cursor,
        if (q != null && q.isNotEmpty) 'q': q,
        if (verdict != null && verdict.isNotEmpty) 'verdict': verdict,
        if (type != null && type.isNotEmpty) 'type': type,
        if (status != null && status.isNotEmpty) 'status': status,
        if (fromDate != null && fromDate.isNotEmpty) 'from': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'to': toDate,
      };

      final response = await _dioClient.dio.get(
        '/api/v1/verifications',
        queryParameters: queryParams,
      );

      return PaginatedVerifications.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to list verifications');
    }
  }

  @override
  Future<PaginatedVerifications> listSavedVerificationsPaginated({
    int limit = 20,
    String? cursor,
  }) async {
    try {
      final response = await _dioClient.dio.get(
        '/api/v1/saved',
        queryParameters: {
          'limit': limit,
          if (cursor != null) 'cursor': cursor,
        },
      );

      return PaginatedVerifications.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to list saved verifications');
    }
  }

  @override
  Future<UserAnalytics> getMyAnalytics() async {
    try {
      final response = await _dioClient.dio.get('/api/v1/analytics/me');
      return UserAnalytics.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to fetch analytics');
    }
  }

  @override
  Future<bool> deleteVerification(String id) async {
    try {
      final response = await _dioClient.dio.delete('/api/v1/verifications/$id');
      return response.data['success'] == true;
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to delete verification');
    }
  }

  @override
  Future<bool> saveVerification(String id, bool save) async {
    try {
      if (save) {
        final response = await _dioClient.dio.post('/api/v1/verifications/$id/save');
        return response.data['saved'] == true;
      } else {
        final response = await _dioClient.dio.delete('/api/v1/verifications/$id/save');
        return response.data['saved'] == false;
      }
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to save verification');
    }
  }

  @override
  Future<List<ClaimModel>> listClaims(String verificationId) async {
    try {
      final response = await _dioClient.dio.get('/api/v1/verifications/$verificationId/claims');
      final items = response.data['items'] as List<dynamic>? ?? [];
      return items.map((e) => ClaimModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to list claims');
    }
  }

  @override
  Future<List<SourceModel>> listSources(
    String verificationId, {
    int limit = 10,
    String? cursor,
  }) async {
    try {
      final response = await _dioClient.dio.get(
        '/api/v1/verifications/$verificationId/sources',
        queryParameters: {
          'limit': limit,
          if (cursor != null) 'cursor': cursor,
        },
      );
      final items = response.data['items'] as List<dynamic>? ?? [];
      return items.map((e) => SourceModel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to list sources');
    }
  }

  @override
  Future<JobProgress> getJobStatus(String jobId) async {
    try {
      final response = await _dioClient.dio.get('/api/v1/jobs/$jobId');
      return JobProgress.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to get job status');
    }
  }

  @override
  Stream<JobProgress> watchJobStatus(String jobId) {
    late StreamController<JobProgress> controller;
    StreamSubscription? firestoreSub;
    Timer? pollingTimer;

    void startPolling() {
      pollingTimer = Timer.periodic(const Duration(milliseconds: 1200), (timer) async {
        try {
          final progress = await getJobStatus(jobId);
          if (!controller.isClosed) {
            controller.add(progress);
            if (progress.isCompleted || progress.isFailed) {
              timer.cancel();
            }
          }
        } catch (e) {
          if (!controller.isClosed) {
            // Keep retrying on transient poll errors
          }
        }
      });
    }

    controller = StreamController<JobProgress>(
      onListen: () {
        try {
          if (_firestore == null) {
            startPolling();
            return;
          }
          // Listen to Firestore real-time snapshot on jobs/{jobId}
          firestoreSub = _firestore.collection('jobs').doc(jobId).snapshots().listen(
            (snapshot) {
              if (snapshot.exists && snapshot.data() != null) {
                final data = Map<String, dynamic>.from(snapshot.data()!);
                data['jobId'] = data['jobId'] ?? jobId;
                controller.add(JobProgress.fromJson(data));
              } else {
                // Document not yet created or Firestore not populated, fallback to HTTP poll
                if (pollingTimer == null) startPolling();
              }
            },
            onError: (_) {
              if (pollingTimer == null) startPolling();
            },
          );
        } catch (_) {
          startPolling();
        }
      },
      onCancel: () {
        firestoreSub?.cancel();
        pollingTimer?.cancel();
      },
    );

    return controller.stream;
  }
}
