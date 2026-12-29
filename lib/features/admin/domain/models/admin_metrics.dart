import 'package:flutter/foundation.dart';

@immutable
class FailedJobSummary {
  final String jobId;
  final String? verificationId;
  final String errorCategory;
  final String? errorMessage;
  final String createdAt;
  final int? durationMs;

  const FailedJobSummary({
    required this.jobId,
    this.verificationId,
    required this.errorCategory,
    this.errorMessage,
    required this.createdAt,
    this.durationMs,
  });

  factory FailedJobSummary.fromJson(Map<String, dynamic> json) {
    return FailedJobSummary(
      jobId: json['jobId'] as String? ?? '',
      verificationId: json['verificationId'] as String?,
      errorCategory: json['errorCategory'] as String? ?? 'UNKNOWN_ERROR',
      errorMessage: json['errorMessage'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
      durationMs: (json['durationMs'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'jobId': jobId,
      'verificationId': verificationId,
      'errorCategory': errorCategory,
      'errorMessage': errorMessage,
      'createdAt': createdAt,
      'durationMs': durationMs,
    };
  }
}

@immutable
class AdminMetrics {
  final int usersCount;
  final int totalJobs;
  final Map<String, int> jobsByStatus;
  final int claimsProcessed;
  final int systemErrors;
  final double averageProcessingTimeMs;
  final Map<String, double> stageDurationsMs;
  final Map<String, dynamic> apiUsagePerProvider;
  final Map<String, int> storageUsage;
  final List<FailedJobSummary> failedJobs;

  const AdminMetrics({
    this.usersCount = 0,
    this.totalJobs = 0,
    this.jobsByStatus = const {},
    this.claimsProcessed = 0,
    this.systemErrors = 0,
    this.averageProcessingTimeMs = 0.0,
    this.stageDurationsMs = const {},
    this.apiUsagePerProvider = const {},
    this.storageUsage = const {},
    this.failedJobs = const [],
  });

  factory AdminMetrics.fromJson(Map<String, dynamic> json) {
    final statusMap = <String, int>{};
    if (json['jobsByStatus'] is Map) {
      (json['jobsByStatus'] as Map).forEach((k, v) {
        statusMap[k.toString()] = (v as num?)?.toInt() ?? 0;
      });
    }

    final stageMap = <String, double>{};
    if (json['stageDurationsMs'] is Map) {
      (json['stageDurationsMs'] as Map).forEach((k, v) {
        stageMap[k.toString()] = (v as num?)?.toDouble() ?? 0.0;
      });
    }

    final storageMap = <String, int>{};
    if (json['storageUsage'] is Map) {
      (json['storageUsage'] as Map).forEach((k, v) {
        storageMap[k.toString()] = (v as num?)?.toInt() ?? 0;
      });
    }

    final failedList = <FailedJobSummary>[];
    if (json['failedJobs'] is List) {
      for (final item in json['failedJobs'] as List) {
        if (item is Map<String, dynamic>) {
          failedList.add(FailedJobSummary.fromJson(item));
        }
      }
    }

    return AdminMetrics(
      usersCount: (json['usersCount'] as num?)?.toInt() ?? 0,
      totalJobs: (json['totalJobs'] as num?)?.toInt() ?? 0,
      jobsByStatus: statusMap,
      claimsProcessed: (json['claimsProcessed'] as num?)?.toInt() ?? 0,
      systemErrors: (json['systemErrors'] as num?)?.toInt() ?? 0,
      averageProcessingTimeMs:
          (json['averageProcessingTimeMs'] as num?)?.toDouble() ?? 0.0,
      stageDurationsMs: stageMap,
      apiUsagePerProvider:
          (json['apiUsagePerProvider'] as Map<String, dynamic>?) ?? {},
      storageUsage: storageMap,
      failedJobs: failedList,
    );
  }
}
