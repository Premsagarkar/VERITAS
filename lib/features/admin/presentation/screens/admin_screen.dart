import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/features/admin/domain/models/admin_metrics.dart';
import 'package:veritas/features/admin/presentation/providers/admin_provider.dart';
import 'package:veritas/features/auth/presentation/providers/auth_provider.dart';
import 'package:veritas/features/auth/presentation/providers/profile_provider.dart';

class AdminColors {
  static const Color primary = Color(0xFF0D9488);
  static const Color accent = Color(0xFF6366F1);
  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
}

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authUser = ref.watch(currentUserProvider);
    final userProfileAsync = ref.watch(userProfileProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isAdmin = authUser?.isAdmin == true ||
        (userProfileAsync.value?.isAdmin == true);

    if (!isAdmin) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Admin Console'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.gpp_bad_rounded,
                  size: 72,
                  color: AdminColors.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Access Denied',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AdminColors.error,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This console is restricted to system administrators with the admin custom claim enabled.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: isDark ? Colors.grey[400] : Colors.grey[700],
                      ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Back to Dashboard'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final adminState = ref.watch(adminNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Operations & Metrics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Metrics',
            onPressed: () => ref.read(adminNotifierProvider.notifier).refresh(),
          ),
        ],
      ),
      body: adminState.isLoading && adminState.metrics == null
          ? const Center(child: CircularProgressIndicator())
          : adminState.errorMessage != null && adminState.metrics == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 48, color: AdminColors.error),
                        const SizedBox(height: 12),
                        Text(
                          adminState.errorMessage!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () =>
                              ref.read(adminNotifierProvider.notifier).refresh(),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(adminNotifierProvider.notifier).refresh(),
                  child: _buildMetricsContent(
                      context, adminState.metrics ?? const AdminMetrics(), isDark),
                ),
    );
  }

  Widget _buildMetricsContent(
      BuildContext context, AdminMetrics metrics, bool isDark) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        // Privacy banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[900] : Colors.blueGrey[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? Colors.grey[800]! : Colors.blueGrey[200]!,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.shield_outlined,
                  size: 20, color: AdminColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Privacy Shield Active: Private user text, claims, and prompt bodies are never exposed or stored in admin logs.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isDark ? Colors.grey[300] : Colors.blueGrey[800],
                      ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Section: System KPIs
        Text(
          'System Overview',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.45,
          children: [
            _buildKpiCard(
              context,
              title: 'Registered Users',
              value: '${metrics.usersCount}',
              icon: Icons.people_alt_outlined,
              color: AdminColors.primary,
              isDark: isDark,
            ),
            _buildKpiCard(
              context,
              title: 'Total Verification Jobs',
              value: '${metrics.totalJobs}',
              icon: Icons.assignment_outlined,
              color: AdminColors.accent,
              isDark: isDark,
            ),
            _buildKpiCard(
              context,
              title: 'Claims Processed',
              value: '${metrics.claimsProcessed}',
              icon: Icons.verified_outlined,
              color: AdminColors.success,
              isDark: isDark,
            ),
            _buildKpiCard(
              context,
              title: 'System Errors',
              value: '${metrics.systemErrors}',
              icon: Icons.warning_amber_rounded,
              color: metrics.systemErrors > 0
                  ? AdminColors.error
                  : AdminColors.success,
              isDark: isDark,
            ),
            _buildKpiCard(
              context,
              title: 'Avg Latency',
              value: '${metrics.averageProcessingTimeMs.toStringAsFixed(0)} ms',
              icon: Icons.speed_outlined,
              color: Colors.orange,
              isDark: isDark,
            ),
            _buildKpiCard(
              context,
              title: 'DB Records',
              value: '${metrics.storageUsage['estimatedDatabaseRecords'] ?? 0}',
              icon: Icons.storage_outlined,
              color: Colors.teal,
              isDark: isDark,
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Section: Jobs by Status Breakdown
        Text(
          'Jobs by Operational Status',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        _buildJobsStatusSection(context, metrics, isDark),
        const SizedBox(height: 24),

        // Section: Provider Usage Breakdown
        Text(
          'API Usage per Provider',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        _buildProviderUsageSection(context, metrics, isDark),
        const SizedBox(height: 24),

        // Section: Operational Failed Jobs
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Failed Jobs (Sanitized)',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Chip(
              label: Text('${metrics.failedJobs.length} logged'),
              labelStyle: const TextStyle(fontSize: 11),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildFailedJobsSection(context, metrics, isDark),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobsStatusSection(
      BuildContext context, AdminMetrics metrics, bool isDark) {
    final statusList = [
      {'status': 'COMPLETED', 'color': AdminColors.success},
      {'status': 'PROCESSING', 'color': AdminColors.primary},
      {'status': 'RETRIEVING_EVIDENCE', 'color': Colors.indigo},
      {'status': 'ANALYZING', 'color': Colors.purple},
      {'status': 'QUEUED', 'color': Colors.orange},
      {'status': 'FAILED', 'color': AdminColors.error},
    ];

    final total = metrics.totalJobs > 0 ? metrics.totalJobs : 1;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: statusList.map((item) {
            final key = item['status'] as String;
            final color = item['color'] as Color;
            final count = metrics.jobsByStatus[key] ?? 0;
            final pct = (count / total * 100).toStringAsFixed(1);

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            key.replaceAll('_', ' '),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                      Text(
                        '$count ($pct%)',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: count / total,
                      backgroundColor:
                          isDark ? Colors.grey[800] : Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildProviderUsageSection(
      BuildContext context, AdminMetrics metrics, bool isDark) {
    if (metrics.apiUsagePerProvider.isEmpty) {
      return const Center(child: Text('No API usage recorded yet.'));
    }

    return Column(
      children: metrics.apiUsagePerProvider.entries.map((entry) {
        final name = entry.key.toUpperCase();
        final data = entry.value as Map<String, dynamic>? ?? {};
        final calls = data['calls'] ?? 0;
        final tokens = data['tokens'] ?? 0;
        final cost = data['costUsd'] ?? 0.0;
        final latency = data['avgLatencyMs'] ?? 0.0;

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            ),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AdminColors.primary.withValues(alpha: 0.15),
              child: const Icon(Icons.cloud_outlined,
                  size: 20, color: AdminColors.primary),
            ),
            title: Text(name,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
                'Calls: $calls  •  Tokens: $tokens  •  Latency: ${latency}ms'),
            trailing: Text(
              '\$$cost',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AdminColors.success,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFailedJobsSection(
      BuildContext context, AdminMetrics metrics, bool isDark) {
    if (metrics.failedJobs.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
          ),
        ),
        child: const Padding(
          padding: EdgeInsets.all(24.0),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.check_circle_outline,
                    size: 36, color: AdminColors.success),
                SizedBox(height: 8),
                Text('Zero failed jobs recorded! System operating smoothly.'),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: metrics.failedJobs.map((fj) {
        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: AdminColors.error.withValues(alpha: 0.3),
            ),
          ),
          child: ExpansionTile(
            leading: const Icon(Icons.error_outline, color: AdminColors.error),
            title: Text(
              fj.errorCategory,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AdminColors.error,
              ),
            ),
            subtitle: Text('Job ID: ${fj.jobId}'),
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (fj.verificationId != null)
                        Text('Verification ID: ${fj.verificationId}',
                            style: const TextStyle(fontSize: 12)),
                      Text('Recorded At: ${fj.createdAt}',
                          style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 6),
                      Text(
                        'Operational Error Message: ${fj.errorMessage ?? "Aborted"}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
