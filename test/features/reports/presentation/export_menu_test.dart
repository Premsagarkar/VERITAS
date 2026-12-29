import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/reports/data/reports_repository.dart';
import 'package:veritas/features/reports/presentation/widgets/export_menu_bottom_sheet.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

class MockReportsRepository implements ReportsRepository {
  bool downloadPdfCalled = false;
  bool exportJsonCalled = false;
  bool exportCsvCalled = false;
  bool shareTextCalled = false;

  @override
  Future<Uint8List> downloadPdfReport(String verificationId) async {
    downloadPdfCalled = true;
    return Uint8List.fromList([37, 80, 68, 70]); // %PDF
  }

  @override
  Future<Map<String, dynamic>> exportJsonReport(String verificationId) async {
    exportJsonCalled = true;
    return {'version': '1.0', 'id': verificationId};
  }

  @override
  Future<String> exportCsvReport(String verificationId) async {
    exportCsvCalled = true;
    return 'Claim ID,Verdict\nCLM-001,SUPPORTED';
  }

  @override
  Future<String> saveReportToDevice(String fileName, Uint8List bytes) async {
    return '/mock/path/$fileName';
  }

  @override
  Future<void> shareReportFile(String filePath, {String? text}) async {}

  @override
  Future<void> shareText(String text, {String? subject}) async {
    shareTextCalled = true;
  }
}

void main() {
  const sampleVerification = VerificationDetail(
    id: 'v-export-test',
    title: 'Sample Verification Report',
    text: 'Water boils at 100 degrees Celsius.',
    status: 'COMPLETED',
    verdict: 'SUPPORTED',
    confidenceScore: 0.95,
    claimCount: 1,
    evidenceCoverage: 100.0,
  );

  testWidgets('ExportMenuBottomSheet renders all export options and triggers actions',
      (WidgetTester tester) async {
    final mockRepo = MockReportsRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reportsRepositoryProvider.overrideWithValue(mockRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                key: const Key('open_sheet_button'),
                onPressed: () => ExportMenuBottomSheet.show(ctx, sampleVerification),
                child: const Text('Open Export Menu'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Bottom Sheet
    await tester.tap(find.byKey(const Key('open_sheet_button')));
    await tester.pumpAndSettle();

    // Verify Title and Options
    expect(find.text('Export & Share Report'), findsOneWidget);
    expect(find.byKey(const Key('export_download_pdf_button')), findsOneWidget);
    expect(find.byKey(const Key('export_share_pdf_button')), findsOneWidget);
    expect(find.byKey(const Key('export_share_summary_button')), findsOneWidget);
    expect(find.byKey(const Key('export_json_button')), findsOneWidget);
    expect(find.byKey(const Key('export_csv_button')), findsOneWidget);

    // Tap Download PDF
    await tester.tap(find.byKey(const Key('export_download_pdf_button')));
    await tester.pumpAndSettle();

    expect(mockRepo.downloadPdfCalled, true);
    expect(find.textContaining('PDF Report saved to:'), findsOneWidget);
  });
}
