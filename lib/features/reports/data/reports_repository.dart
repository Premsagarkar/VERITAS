import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/network/dio_client.dart';

abstract class ReportsRepository {
  Future<Uint8List> downloadPdfReport(String verificationId);
  Future<Map<String, dynamic>> exportJsonReport(String verificationId);
  Future<String> exportCsvReport(String verificationId);
  Future<String> saveReportToDevice(String fileName, Uint8List bytes);
  Future<void> shareReportFile(String filePath, {String? text});
  Future<void> shareText(String text, {String? subject});
}

class ReportsRepositoryImpl implements ReportsRepository {
  final DioClient _dioClient;

  ReportsRepositoryImpl({required DioClient dioClient}) : _dioClient = dioClient;

  @override
  Future<Uint8List> downloadPdfReport(String verificationId) async {
    try {
      final response = await _dioClient.dio.get<List<int>>(
        '/api/v1/reports/$verificationId/pdf',
        options: Options(responseType: ResponseType.bytes),
      );
      if (response.data == null) {
        throw ServerException('Failed to download PDF: empty response data');
      }
      return Uint8List.fromList(response.data!);
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to export PDF report');
    }
  }

  @override
  Future<Map<String, dynamic>> exportJsonReport(String verificationId) async {
    try {
      final response = await _dioClient.dio.get('/api/v1/reports/$verificationId/json');
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to export JSON report');
    }
  }

  @override
  Future<String> exportCsvReport(String verificationId) async {
    try {
      final response = await _dioClient.dio.get<String>(
        '/api/v1/reports/$verificationId/csv',
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      if (e.error is AppException) throw e.error as AppException;
      throw ServerException(e.message ?? 'Failed to export CSV report');
    }
  }

  @override
  Future<String> saveReportToDevice(String fileName, Uint8List bytes) async {
    try {
      Directory dir;
      try {
        dir = await getApplicationDocumentsDirectory();
      } catch (_) {
        dir = await getTemporaryDirectory();
      }
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      return file.path;
    } catch (e) {
      throw ServerException('Failed to save file to device: $e');
    }
  }

  @override
  Future<void> shareReportFile(String filePath, {String? text}) async {
    try {
      await Share.shareXFiles(
        [XFile(filePath)],
        text: text ?? 'VERITAS Verification Report',
      );
    } catch (e) {
      throw ServerException('Failed to share report file: $e');
    }
  }

  @override
  Future<void> shareText(String text, {String? subject}) async {
    try {
      await Share.share(text, subject: subject);
    } catch (e) {
      throw ServerException('Failed to share text: $e');
    }
  }
}

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  return ReportsRepositoryImpl(dioClient: dioClient);
});
