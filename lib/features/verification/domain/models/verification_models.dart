class EvidencePassage {
  final String sourceName;
  final String? title;
  final String url;
  final String? publishedDate;
  final String quote;
  final String? explanation;
  final String sourceType;
  final double authorityScore;
  final double qualityScore;

  const EvidencePassage({
    required this.sourceName,
    this.title,
    required this.url,
    this.publishedDate,
    required this.quote,
    this.explanation,
    this.sourceType = 'Documented Evidence',
    this.authorityScore = 0.8,
    this.qualityScore = 0.8,
  });

  factory EvidencePassage.fromJson(Map<String, dynamic> json) {
    return EvidencePassage(
      sourceName: json['sourceName'] as String? ?? 'Evidence Source',
      title: json['title'] as String?,
      url: json['url'] as String? ?? '',
      publishedDate: json['publishedDate'] as String?,
      quote: json['quote'] as String? ?? '',
      explanation: json['explanation'] as String?,
      sourceType: json['sourceType'] as String? ?? 'Documented Evidence',
      authorityScore: (json['authorityScore'] as num?)?.toDouble() ?? 0.8,
      qualityScore: (json['qualityScore'] as num?)?.toDouble() ?? 0.8,
    );
  }

  Map<String, dynamic> toJson() => {
        'sourceName': sourceName,
        'title': title,
        'url': url,
        'publishedDate': publishedDate,
        'quote': quote,
        'explanation': explanation,
        'sourceType': sourceType,
        'authorityScore': authorityScore,
        'qualityScore': qualityScore,
      };
}

class ConflictInfo {
  final bool conflictDetected;
  final int supportingCount;
  final int contradictingCount;
  final String strongerSide;
  final String authorityComparison;
  final double remainingUncertainty;

  const ConflictInfo({
    required this.conflictDetected,
    this.supportingCount = 0,
    this.contradictingCount = 0,
    this.strongerSide = 'none',
    this.authorityComparison = '',
    this.remainingUncertainty = 0.0,
  });

  factory ConflictInfo.fromJson(Map<String, dynamic> json) {
    return ConflictInfo(
      conflictDetected: json['conflictDetected'] as bool? ?? false,
      supportingCount: json['supportingCount'] as int? ?? 0,
      contradictingCount: json['contradictingCount'] as int? ?? 0,
      strongerSide: json['strongerSide'] as String? ?? 'none',
      authorityComparison: json['authorityComparison'] as String? ?? '',
      remainingUncertainty: (json['remainingUncertainty'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'conflictDetected': conflictDetected,
        'supportingCount': supportingCount,
        'contradictingCount': contradictingCount,
        'strongerSide': strongerSide,
        'authorityComparison': authorityComparison,
        'remainingUncertainty': remainingUncertainty,
      };
}

class TemporalInfo {
  final String? claimTimeframe;
  final bool isCurrentClaim;
  final bool outdatedFlag;
  final String? explanation;

  const TemporalInfo({
    this.claimTimeframe,
    this.isCurrentClaim = false,
    this.outdatedFlag = false,
    this.explanation,
  });

  factory TemporalInfo.fromJson(Map<String, dynamic> json) {
    return TemporalInfo(
      claimTimeframe: json['claimTimeframe'] as String?,
      isCurrentClaim: json['isCurrentClaim'] as bool? ?? false,
      outdatedFlag: json['outdatedFlag'] as bool? ?? false,
      explanation: json['explanation'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'claimTimeframe': claimTimeframe,
        'isCurrentClaim': isCurrentClaim,
        'outdatedFlag': outdatedFlag,
        'explanation': explanation,
      };
}

class ClaimModel {
  final String id;
  final String verificationId;
  final String? ownerId;
  final String originalClaim;
  final String resolvedClaim;
  final String verdict; // SUPPORTED | CONTRADICTED | UNSUPPORTED
  final double confidenceScore;
  final int supportingSourcesCount;
  final int contradictingSourcesCount;
  final int neutralSourcesCount;
  final List<EvidencePassage> supportingPassages;
  final List<EvidencePassage> contradictingPassages;
  final ConflictInfo? conflict;
  final TemporalInfo? temporal;
  final String? explanation;
  final int? pageNumber;
  final int? paragraphIndex;
  final List<String> citationMarkers;
  final String? citationStatus;
  final String? sourceAvailability;
  final String? citationSourceUrl;
  final String? createdAt;

  const ClaimModel({
    required this.id,
    required this.verificationId,
    this.ownerId,
    required this.originalClaim,
    required this.resolvedClaim,
    required this.verdict,
    required this.confidenceScore,
    this.supportingSourcesCount = 0,
    this.contradictingSourcesCount = 0,
    this.neutralSourcesCount = 0,
    this.supportingPassages = const [],
    this.contradictingPassages = const [],
    this.conflict,
    this.temporal,
    this.explanation,
    this.pageNumber,
    this.paragraphIndex,
    this.citationMarkers = const [],
    this.citationStatus,
    this.sourceAvailability,
    this.citationSourceUrl,
    this.createdAt,
  });

  factory ClaimModel.fromJson(Map<String, dynamic> json) {
    final suppList = (json['supportingPassages'] as List<dynamic>?)
            ?.map((e) => EvidencePassage.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final contraList = (json['contradictingPassages'] as List<dynamic>?)
            ?.map((e) => EvidencePassage.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return ClaimModel(
      id: json['id'] as String? ?? 'CLM-000',
      verificationId: json['verificationId'] as String? ?? '',
      ownerId: json['ownerId'] as String?,
      originalClaim: json['originalClaim'] as String? ?? '',
      resolvedClaim: json['resolvedClaim'] as String? ?? json['originalClaim'] as String? ?? '',
      verdict: json['verdict'] as String? ?? 'UNSUPPORTED',
      confidenceScore: (json['confidenceScore'] as num?)?.toDouble() ?? 0.0,
      supportingSourcesCount: json['supportingSourcesCount'] as int? ?? suppList.length,
      contradictingSourcesCount: json['contradictingSourcesCount'] as int? ?? contraList.length,
      neutralSourcesCount: json['neutralSourcesCount'] as int? ?? 0,
      supportingPassages: suppList,
      contradictingPassages: contraList,
      conflict: json['conflict'] != null
          ? ConflictInfo.fromJson(json['conflict'] as Map<String, dynamic>)
          : null,
      temporal: json['temporal'] != null
          ? TemporalInfo.fromJson(json['temporal'] as Map<String, dynamic>)
          : null,
      explanation: json['explanation'] as String?,
      pageNumber: (json['pageNumber'] as num?)?.toInt(),
      paragraphIndex: (json['paragraphIndex'] as num?)?.toInt(),
      citationMarkers: (json['citationMarkers'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      citationStatus: json['citationStatus'] as String?,
      sourceAvailability: json['sourceAvailability'] as String?,
      citationSourceUrl: json['citationSourceUrl'] as String?,
      createdAt: json['createdAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'verificationId': verificationId,
        'ownerId': ownerId,
        'originalClaim': originalClaim,
        'resolvedClaim': resolvedClaim,
        'verdict': verdict,
        'confidenceScore': confidenceScore,
        'supportingSourcesCount': supportingSourcesCount,
        'contradictingSourcesCount': contradictingSourcesCount,
        'neutralSourcesCount': neutralSourcesCount,
        'supportingPassages': supportingPassages.map((e) => e.toJson()).toList(),
        'contradictingPassages': contradictingPassages.map((e) => e.toJson()).toList(),
        'conflict': conflict?.toJson(),
        'temporal': temporal?.toJson(),
        'explanation': explanation,
        'pageNumber': pageNumber,
        'paragraphIndex': paragraphIndex,
        'citationMarkers': citationMarkers,
        'citationStatus': citationStatus,
        'sourceAvailability': sourceAvailability,
        'citationSourceUrl': citationSourceUrl,
        'createdAt': createdAt,
      };
}

class SourceModel {
  final String id;
  final String? verificationId;
  final String? ownerId;
  final String sourceName;
  final String title;
  final String url;
  final String? publishedDate;
  final String provider;
  final String sourceType;
  final double authorityScore;
  final double qualityScore;
  final String? reliabilityRationale;
  final List<dynamic> stances;
  final String? createdAt;

  const SourceModel({
    required this.id,
    this.verificationId,
    this.ownerId,
    required this.sourceName,
    required this.title,
    required this.url,
    this.publishedDate,
    required this.provider,
    this.sourceType = 'General Web / Other',
    this.authorityScore = 0.5,
    this.qualityScore = 0.5,
    this.reliabilityRationale,
    this.stances = const [],
    this.createdAt,
  });

  factory SourceModel.fromJson(Map<String, dynamic> json) {
    return SourceModel(
      id: json['id'] as String? ?? '',
      verificationId: json['verificationId'] as String?,
      ownerId: json['ownerId'] as String?,
      sourceName: json['sourceName'] as String? ?? 'Source',
      title: json['title'] as String? ?? '',
      url: json['url'] as String? ?? '',
      publishedDate: json['publishedDate'] as String?,
      provider: json['provider'] as String? ?? 'Evidence Provider',
      sourceType: json['sourceType'] as String? ?? 'General Web / Other',
      authorityScore: (json['authorityScore'] as num?)?.toDouble() ?? 0.5,
      qualityScore: (json['qualityScore'] as num?)?.toDouble() ?? 0.5,
      reliabilityRationale: json['reliabilityRationale'] as String?,
      stances: json['stances'] as List<dynamic>? ?? [],
      createdAt: json['createdAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'verificationId': verificationId,
        'ownerId': ownerId,
        'sourceName': sourceName,
        'title': title,
        'url': url,
        'publishedDate': publishedDate,
        'provider': provider,
        'sourceType': sourceType,
        'authorityScore': authorityScore,
        'qualityScore': qualityScore,
        'reliabilityRationale': reliabilityRationale,
        'stances': stances,
        'createdAt': createdAt,
      };
}

class VerificationDetail {
  final String id;
  final String? ownerId;
  final String text;
  final String? title;
  final String status;
  final String? verdict;
  final double? confidenceScore;
  final int claimCount;
  final int supportedCount;
  final int contradictedCount;
  final int unsupportedCount;
  final double evidenceCoverage;
  final String? explanation;
  final bool conflict;
  final int conflictCount;
  final bool temporal;
  final int temporalCount;
  final bool saved;
  final Map<String, dynamic>? documentSummary;
  final List<ClaimModel> claims;
  final List<SourceModel> sources;
  final String? type;
  final String? createdAt;
  final String? updatedAt;

  const VerificationDetail({
    required this.id,
    this.ownerId,
    required this.text,
    this.title,
    required this.status,
    this.verdict,
    this.confidenceScore,
    this.claimCount = 0,
    this.supportedCount = 0,
    this.contradictedCount = 0,
    this.unsupportedCount = 0,
    this.evidenceCoverage = 0.0,
    this.explanation,
    this.conflict = false,
    this.conflictCount = 0,
    this.temporal = false,
    this.temporalCount = 0,
    this.saved = false,
    this.documentSummary,
    this.claims = const [],
    this.sources = const [],
    this.type,
    this.createdAt,
    this.updatedAt,
  });

  VerificationDetail copyWith({
    bool? saved,
    List<ClaimModel>? claims,
    List<SourceModel>? sources,
    String? type,
  }) {
    return VerificationDetail(
      id: id,
      ownerId: ownerId,
      text: text,
      title: title,
      status: status,
      verdict: verdict,
      confidenceScore: confidenceScore,
      claimCount: claimCount,
      supportedCount: supportedCount,
      contradictedCount: contradictedCount,
      unsupportedCount: unsupportedCount,
      evidenceCoverage: evidenceCoverage,
      explanation: explanation,
      conflict: conflict,
      conflictCount: conflictCount,
      temporal: temporal,
      temporalCount: temporalCount,
      saved: saved ?? this.saved,
      documentSummary: documentSummary,
      claims: claims ?? this.claims,
      sources: sources ?? this.sources,
      type: type ?? this.type,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory VerificationDetail.fromJson(Map<String, dynamic> json) {
    final claimsList = (json['claims'] as List<dynamic>?)
            ?.map((e) => ClaimModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final sourcesList = (json['sources'] as List<dynamic>?)
            ?.map((e) => SourceModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    final rawClaimCount = (json['claimCount'] as int?) ?? (json['claimsCount'] as int?) ?? 0;
    final resolvedClaimCount = rawClaimCount > 0 ? rawClaimCount : claimsList.length;

    final rawSupported = json['supportedCount'] as int? ?? 0;
    final rawContradicted = json['contradictedCount'] as int? ?? 0;
    final rawUnsupported = json['unsupportedCount'] as int? ?? 0;
    final bool useDerivedCounts =
        claimsList.isNotEmpty && (rawSupported + rawContradicted + rawUnsupported == 0);

    final resolvedSupported = useDerivedCounts
        ? claimsList.where((c) => c.verdict.toUpperCase() == 'SUPPORTED').length
        : rawSupported;
    final resolvedContradicted = useDerivedCounts
        ? claimsList.where((c) => c.verdict.toUpperCase() == 'CONTRADICTED').length
        : rawContradicted;
    final resolvedUnsupported = useDerivedCounts
        ? claimsList
            .where((c) => c.verdict.toUpperCase() == 'UNSUPPORTED')
            .length
        : rawUnsupported;

    return VerificationDetail(
      id: json['id'] as String? ?? '',
      ownerId: json['ownerId'] as String?,
      text: json['text'] as String? ?? '',
      title: json['title'] as String?,
      status: json['status'] as String? ?? 'QUEUED',
      verdict: json['verdict'] as String?,
      confidenceScore: (json['confidenceScore'] as num?)?.toDouble(),
      claimCount: resolvedClaimCount,
      supportedCount: resolvedSupported,
      contradictedCount: resolvedContradicted,
      unsupportedCount: resolvedUnsupported,
      evidenceCoverage: (json['evidenceCoverage'] as num?)?.toDouble() ?? 0.0,
      explanation: json['explanation'] as String?,
      conflict: json['conflict'] as bool? ?? false,
      conflictCount: json['conflictCount'] as int? ?? 0,
      temporal: json['temporal'] as bool? ?? false,
      temporalCount: json['temporalCount'] as int? ?? 0,
      saved: json['saved'] as bool? ?? false,
      documentSummary: json['documentSummary'] as Map<String, dynamic>?,
      claims: claimsList,
      sources: sourcesList,
      type: json['type'] as String?,
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerId': ownerId,
        'text': text,
        'title': title,
        'status': status,
        'verdict': verdict,
        'confidenceScore': confidenceScore,
        'claimCount': claimCount,
        'supportedCount': supportedCount,
        'contradictedCount': contradictedCount,
        'unsupportedCount': unsupportedCount,
        'evidenceCoverage': evidenceCoverage,
        'explanation': explanation,
        'conflict': conflict,
        'conflictCount': conflictCount,
        'temporal': temporal,
        'temporalCount': temporalCount,
        'saved': saved,
        'claims': claims.map((e) => e.toJson()).toList(),
        'sources': sources.map((e) => e.toJson()).toList(),
        'type': type,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };
}

class JobProgress {
  final String jobId;
  final String? verificationId;
  final String status;
  final String? stage;
  final String? stageMessage;
  final double progress;
  final String? verdict;
  final double? confidenceScore;
  final int claimsCount;
  final String? errorMessage;
  final String? createdAt;
  final String? updatedAt;

  const JobProgress({
    required this.jobId,
    this.verificationId,
    required this.status,
    this.stage,
    this.stageMessage,
    this.progress = 0.0,
    this.verdict,
    this.confidenceScore,
    this.claimsCount = 0,
    this.errorMessage,
    this.createdAt,
    this.updatedAt,
  });

  bool get isCompleted => status.toUpperCase() == 'COMPLETED';
  bool get isFailed => status.toUpperCase() == 'FAILED';

  factory JobProgress.fromJson(Map<String, dynamic> json) {
    return JobProgress(
      jobId: json['jobId'] as String? ?? '',
      verificationId: json['verificationId'] as String?,
      status: json['status'] as String? ?? 'QUEUED',
      stage: json['stage'] as String?,
      stageMessage: json['stageMessage'] as String?,
      progress: (json['progress'] as num?)?.toDouble() ?? 0.0,
      verdict: json['verdict'] as String?,
      confidenceScore: (json['confidenceScore'] as num?)?.toDouble(),
      claimsCount: json['claimsCount'] as int? ?? 0,
      errorMessage: json['errorMessage'] as String?,
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'jobId': jobId,
        'verificationId': verificationId,
        'status': status,
        'stage': stage,
        'stageMessage': stageMessage,
        'progress': progress,
        'verdict': verdict,
        'confidenceScore': confidenceScore,
        'claimsCount': claimsCount,
        'errorMessage': errorMessage,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };
}

class VerificationSubmissionResponse {
  final String verificationId;
  final String jobId;

  const VerificationSubmissionResponse({
    required this.verificationId,
    required this.jobId,
  });

  factory VerificationSubmissionResponse.fromJson(Map<String, dynamic> json) {
    return VerificationSubmissionResponse(
      verificationId: json['verificationId'] as String? ?? '',
      jobId: json['jobId'] as String? ?? '',
    );
  }
}

class UserAnalytics {
  final int totalVerifications;
  final int totalClaimsVerified;
  final int supportedCount;
  final int contradictedCount;
  final int unsupportedCount;
  final double supportedPercentage;
  final double contradictedPercentage;
  final double unsupportedPercentage;
  final int documentsVerified;
  final int savedReportsCount;

  const UserAnalytics({
    this.totalVerifications = 0,
    this.totalClaimsVerified = 0,
    this.supportedCount = 0,
    this.contradictedCount = 0,
    this.unsupportedCount = 0,
    this.supportedPercentage = 0.0,
    this.contradictedPercentage = 0.0,
    this.unsupportedPercentage = 0.0,
    this.documentsVerified = 0,
    this.savedReportsCount = 0,
  });

  factory UserAnalytics.fromJson(Map<String, dynamic> json) {
    return UserAnalytics(
      totalVerifications: (json['totalVerifications'] as num?)?.toInt() ?? 0,
      totalClaimsVerified: (json['totalClaimsVerified'] as num?)?.toInt() ?? 0,
      supportedCount: (json['supportedCount'] as num?)?.toInt() ?? 0,
      contradictedCount: (json['contradictedCount'] as num?)?.toInt() ?? 0,
      unsupportedCount: (json['unsupportedCount'] as num?)?.toInt() ?? 0,
      supportedPercentage: (json['supportedPercentage'] as num?)?.toDouble() ?? 0.0,
      contradictedPercentage: (json['contradictedPercentage'] as num?)?.toDouble() ?? 0.0,
      unsupportedPercentage: (json['unsupportedPercentage'] as num?)?.toDouble() ?? 0.0,
      documentsVerified: (json['documentsVerified'] as num?)?.toInt() ?? 0,
      savedReportsCount: (json['savedReportsCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'totalVerifications': totalVerifications,
        'totalClaimsVerified': totalClaimsVerified,
        'supportedCount': supportedCount,
        'contradictedCount': contradictedCount,
        'unsupportedCount': unsupportedCount,
        'supportedPercentage': supportedPercentage,
        'contradictedPercentage': contradictedPercentage,
        'unsupportedPercentage': unsupportedPercentage,
        'documentsVerified': documentsVerified,
        'savedReportsCount': savedReportsCount,
      };
}

class PaginatedVerifications {
  final List<VerificationDetail> items;
  final String? nextCursor;
  final bool hasMore;
  final int total;

  const PaginatedVerifications({
    required this.items,
    this.nextCursor,
    required this.hasMore,
    required this.total,
  });

  factory PaginatedVerifications.fromJson(Map<String, dynamic> json) {
    final list = (json['items'] as List<dynamic>?)
            ?.map((e) => VerificationDetail.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    return PaginatedVerifications(
      items: list,
      nextCursor: json['nextCursor'] as String?,
      hasMore: json['hasMore'] as bool? ?? false,
      total: json['total'] as int? ?? list.length,
    );
  }

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'nextCursor': nextCursor,
        'hasMore': hasMore,
        'total': total,
      };
}

class ScreenshotOcrResult {
  final String extractedText;
  final int wordCount;
  final int imageWidth;
  final int imageHeight;
  final String? format;
  final double confidence;
  final String? language;
  final String ocrEngine;
  final List<Map<String, dynamic>> blocks;
  final List<String> warnings;
  final Map<String, dynamic>? integrityAnalysis;
  final String? limitations;

  const ScreenshotOcrResult({
    required this.extractedText,
    this.wordCount = 0,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.format,
    this.confidence = 0.0,
    this.language,
    this.ocrEngine = 'rapidocr_onnxruntime',
    this.blocks = const [],
    this.warnings = const [],
    this.integrityAnalysis,
    this.limitations,
  });

  factory ScreenshotOcrResult.fromJson(Map<String, dynamic> json) {
    return ScreenshotOcrResult(
      extractedText: json['extractedText'] as String? ?? '',
      wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
      imageWidth: (json['imageWidth'] as num?)?.toInt() ?? 0,
      imageHeight: (json['imageHeight'] as num?)?.toInt() ?? 0,
      format: json['format'] as String?,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      language: json['language'] as String?,
      ocrEngine: json['ocrEngine'] as String? ?? 'rapidocr_onnxruntime',
      blocks: (json['blocks'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(),
      warnings: (json['warnings'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      integrityAnalysis: json['integrityAnalysis'] as Map<String, dynamic>?,
      limitations: json['limitations'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'extractedText': extractedText,
        'wordCount': wordCount,
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'format': format,
        'confidence': confidence,
        'language': language,
        'ocrEngine': ocrEngine,
        'blocks': blocks,
        'warnings': warnings,
        'integrityAnalysis': integrityAnalysis,
        'limitations': limitations,
      };
}

class CitationVerificationResult {
  final String verdict;
  final double confidenceScore;
  final String claim;
  final String citation;
  final String? resolvedSourceUrl;
  final String? sourceTitle;
  final List<String> sourceAuthors;
  final String? publishedDate;
  final String? journal;
  final String? resolvedDoi;
  final String? canonicalUrl;
  final String? domain;
  final String accessStatus;
  final String detailedStatus;
  final bool metadataMismatch;
  final List<String> retrievedPassages;
  final String? extractedQuote;
  final bool quoteValid;
  final String explanation;
  final String stance;
  final String sourceType;
  final bool isSsrfBlocked;
  final String? limitations;
  final String? verificationId;

  const CitationVerificationResult({
    required this.verdict,
    required this.confidenceScore,
    required this.claim,
    required this.citation,
    this.resolvedSourceUrl,
    this.sourceTitle,
    this.sourceAuthors = const [],
    this.publishedDate,
    this.journal,
    this.resolvedDoi,
    this.canonicalUrl,
    this.domain,
    this.accessStatus = 'OPEN',
    this.detailedStatus = 'CITATION_DOES_NOT_SUPPORT',
    this.metadataMismatch = false,
    this.retrievedPassages = const [],
    this.extractedQuote,
    this.quoteValid = true,
    required this.explanation,
    required this.stance,
    this.sourceType = 'Citation / Source',
    this.isSsrfBlocked = false,
    this.limitations,
    this.verificationId,
  });

  factory CitationVerificationResult.fromJson(Map<String, dynamic> json) {
    return CitationVerificationResult(
      verdict: json['verdict'] as String? ?? 'SOURCE_UNAVAILABLE',
      confidenceScore: (json['confidenceScore'] as num?)?.toDouble() ?? 0.0,
      claim: json['claim'] as String? ?? '',
      citation: json['citation'] as String? ?? '',
      resolvedSourceUrl: json['resolvedSourceUrl'] as String?,
      sourceTitle: json['sourceTitle'] as String?,
      sourceAuthors: (json['sourceAuthors'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      publishedDate: json['publishedDate'] as String?,
      journal: json['journal'] as String?,
      resolvedDoi: json['resolvedDoi'] as String?,
      canonicalUrl: json['canonicalUrl'] as String?,
      domain: json['domain'] as String?,
      accessStatus: json['accessStatus'] as String? ?? 'OPEN',
      detailedStatus: json['detailedStatus'] as String? ?? (json['verdict'] as String? ?? 'SOURCE_UNAVAILABLE'),
      metadataMismatch: json['metadataMismatch'] as bool? ?? false,
      retrievedPassages: (json['retrievedPassages'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      extractedQuote: json['extractedQuote'] as String?,
      quoteValid: json['quoteValid'] as bool? ?? true,
      explanation: json['explanation'] as String? ?? '',
      stance: json['stance'] as String? ?? 'neutral',
      sourceType: json['sourceType'] as String? ?? 'Citation / Source',
      isSsrfBlocked: json['isSsrfBlocked'] as bool? ?? false,
      limitations: json['limitations'] as String?,
      verificationId: json['verificationId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'verdict': verdict,
        'confidenceScore': confidenceScore,
        'claim': claim,
        'citation': citation,
        'resolvedSourceUrl': resolvedSourceUrl,
        'sourceTitle': sourceTitle,
        'sourceAuthors': sourceAuthors,
        'publishedDate': publishedDate,
        'journal': journal,
        'resolvedDoi': resolvedDoi,
        'canonicalUrl': canonicalUrl,
        'domain': domain,
        'accessStatus': accessStatus,
        'metadataMismatch': metadataMismatch,
        'retrievedPassages': retrievedPassages,
        'extractedQuote': extractedQuote,
        'quoteValid': quoteValid,
        'explanation': explanation,
        'stance': stance,
        'sourceType': sourceType,
        'isSsrfBlocked': isSsrfBlocked,
        'limitations': limitations,
        'verificationId': verificationId,
      };
}
