class ClaimResult {
  final String claimId;
  final String claimText;
  final String verdict;
  final double confidence;
  final List<Map<String, dynamic>> evidenceSnippets;
  final String explanation;

  ClaimResult({
    required this.claimId,
    required this.claimText,
    required this.verdict,
    required this.confidence,
    required this.evidenceSnippets,
    required this.explanation,
  });

  factory ClaimResult.fromJson(Map<String, dynamic> json) {
    return ClaimResult(
      claimId: json['claim_id'] ?? '',
      claimText: json['claim_text'] ?? '',
      verdict: json['verdict'] ?? 'UNSUPPORTED',
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      evidenceSnippets: List<Map<String, dynamic>>.from(json['evidence_snippets'] ?? []),
      explanation: json['explanation'] ?? '',
    );
  }
}

class VerificationResult {
  final String verificationId;
  final String userId;
  final String status;
  final List<ClaimResult> claims;
  final double overallScore;
  final String createdAt;

  VerificationResult({
    required this.verificationId,
    required this.userId,
    required this.status,
    required this.claims,
    required this.overallScore,
    required this.createdAt,
  });

  factory VerificationResult.fromJson(Map<String, dynamic> json) {
    var rawClaims = json['claims'] as List? ?? [];
    List<ClaimResult> parsedClaims = rawClaims.map((c) => ClaimResult.fromJson(c)).toList();

    return VerificationResult(
      verificationId: json['verification_id'] ?? '',
      userId: json['user_id'] ?? '',
      status: json['status'] ?? 'completed',
      claims: parsedClaims,
      overallScore: (json['overall_score'] ?? 0.0).toDouble(),
      createdAt: json['created_at'] ?? '',
    );
  }
}
