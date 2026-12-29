import 'package:veritas/features/admin/data/admin_remote_data_source.dart';
import 'package:veritas/features/admin/domain/models/admin_metrics.dart';

abstract class BaseAdminRepository {
  Future<AdminMetrics> getMetrics();
  Future<List<FailedJobSummary>> getFailedJobs();
}

class AdminRepository implements BaseAdminRepository {
  final BaseAdminRemoteDataSource _remoteDataSource;

  AdminRepository({BaseAdminRemoteDataSource? remoteDataSource})
      : _remoteDataSource = remoteDataSource ?? AdminRemoteDataSource();

  @override
  Future<AdminMetrics> getMetrics() => _remoteDataSource.getMetrics();

  @override
  Future<List<FailedJobSummary>> getFailedJobs() =>
      _remoteDataSource.getFailedJobs();
}
