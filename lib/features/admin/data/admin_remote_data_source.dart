import 'package:dio/dio.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/features/admin/domain/models/admin_metrics.dart';

abstract class BaseAdminRemoteDataSource {
  Future<AdminMetrics> getMetrics();
  Future<List<FailedJobSummary>> getFailedJobs();
}

class AdminRemoteDataSource implements BaseAdminRemoteDataSource {
  final DioClient _dioClient;

  AdminRemoteDataSource({DioClient? dioClient})
      : _dioClient = dioClient ?? DioClient();

  @override
  Future<AdminMetrics> getMetrics() async {
    try {
      final response = await _dioClient.dio.get('/api/v1/admin/metrics');
      return AdminMetrics.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      if (e.response?.statusCode == 403) {
        throw ForbiddenException('Administrator privileges required');
      }
      throw ServerException(e.message ?? 'Failed to load admin metrics');
    }
  }

  @override
  Future<List<FailedJobSummary>> getFailedJobs() async {
    try {
      final response = await _dioClient.dio.get('/api/v1/admin/failed-jobs');
      final items = response.data as List<dynamic>? ?? [];
      return items
          .map((e) => FailedJobSummary.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      if (e.response?.statusCode == 403) {
        throw ForbiddenException('Administrator privileges required');
      }
      throw ServerException(e.message ?? 'Failed to load failed jobs');
    }
  }
}
