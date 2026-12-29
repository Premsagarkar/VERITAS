import 'package:flutter/material.dart';
import 'package:veritas/core/network/dio_client.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/shared/models/verification_model.dart';

class VerificationDetailScreen extends StatefulWidget {
  final String verificationId;
  const VerificationDetailScreen({super.key, required this.verificationId});

  @override
  State<VerificationDetailScreen> createState() => _VerificationDetailScreenState();
}

class _VerificationDetailScreenState extends State<VerificationDetailScreen> {
  late Future<VerificationResult> _futureVerification;

  @override
  void initState() {
    super.initState();
    _futureVerification = _fetchVerification();
  }

  Future<VerificationResult> _fetchVerification() async {
    final dioClient = DioClient();
    final response = await dioClient.dio.get('/verifications/${widget.verificationId}');
    return VerificationResult.fromJson(response.data);
  }

  Color _getVerdictColor(String verdict, VerdictColors colors) {
    switch (verdict.toUpperCase()) {
      case 'SUPPORTED':
        return colors.supported;
      case 'CONTRADICTED':
        return colors.contradicted;
      default:
        return colors.unsupported;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final verdictColors = context.verdictColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Verification Report"),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("PDF report available via API /reports/{id}/pdf")),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<VerificationResult>(
        future: _futureVerification,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(
              child: Text(
                "Error: ${snapshot.error}",
                style: TextStyle(color: verdictColors.contradicted),
              ),
            );
          } else if (!snapshot.hasData) {
            return const Center(child: Text("No verification data found"));
          }

          final data = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Overall Trust Score",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "${data.overallScore}%",
                      style: const TextStyle(
                        color: Color(0xFF2DD4BF),
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "Claim Analysis Breakdown",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...data.claims.map((claim) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Chip(
                                label: Text(
                                  claim.verdict,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                backgroundColor:
                                    _getVerdictColor(claim.verdict, verdictColors),
                              ),
                              Text(
                                "Confidence: ${(claim.confidence * 100).toInt()}%",
                                style: TextStyle(
                                  color: isDark
                                      ? const Color(0xFF94A3B8)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            claim.claimText,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(claim.explanation),
                          if (claim.evidenceSnippets.isNotEmpty) ...[
                            const Divider(height: 24),
                            const Text(
                              "Evidence Sources:",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ...claim.evidenceSnippets.map((ev) => Text(
                                  "• ${ev['source_title']}: ${ev['snippet']}",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF64748B),
                                  ),
                                )),
                          ],
                        ],
                      ),
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }
}
