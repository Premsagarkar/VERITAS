import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/features/verification/data/verification_cache_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late VerificationCacheRepository cacheRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    cacheRepo = VerificationCacheRepositoryImpl(prefs);
  });

  test('VerificationCacheRepository caches and retrieves verification items', () async {
    expect(cacheRepo.getCachedVerifications(), isEmpty);

    const item = VerificationDetail(
      id: 'v-cached-1',
      title: 'Cached Report',
      text: 'Sample cached text content',
      status: 'COMPLETED',
      verdict: 'SUPPORTED',
      confidenceScore: 0.91,
      claimCount: 1,
      evidenceCoverage: 100.0,
      saved: true,
    );

    await cacheRepo.cacheVerifications([item]);

    final retrieved = cacheRepo.getCachedVerifications();
    expect(retrieved.length, 1);
    expect(retrieved.first.id, 'v-cached-1');
    expect(retrieved.first.title, 'Cached Report');
    expect(retrieved.first.saved, true);
  });

  test('VerificationCacheRepository caches and retrieves UserAnalytics', () async {
    expect(cacheRepo.getCachedAnalytics(), isNull);

    const analytics = UserAnalytics(
      totalVerifications: 10,
      totalClaimsVerified: 25,
      supportedCount: 18,
      contradictedCount: 4,
      unsupportedCount: 3,
      supportedPercentage: 72.0,
      documentsVerified: 2,
      savedReportsCount: 5,
    );

    await cacheRepo.cacheAnalytics(analytics);

    final retrieved = cacheRepo.getCachedAnalytics();
    expect(retrieved, isNotNull);
    expect(retrieved!.totalVerifications, 10);
    expect(retrieved.supportedPercentage, 72.0);
    expect(retrieved.savedReportsCount, 5);
  });

  test('VerificationCacheRepository clears cache correctly', () async {
    const item = VerificationDetail(
      id: 'v-1',
      text: 'Text',
      status: 'COMPLETED',
    );
    await cacheRepo.cacheVerifications([item]);
    await cacheRepo.cacheAnalytics(const UserAnalytics(totalVerifications: 5));

    await cacheRepo.clearCache();

    expect(cacheRepo.getCachedVerifications(), isEmpty);
    expect(cacheRepo.getCachedAnalytics(), isNull);
  });
}
