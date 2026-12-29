from backend.app.verification.claim_extractor import (
    ClaimExtractorProtocol,
    LLMClaimExtractor,
)
from backend.app.verification.comparator import (
    ComparisonResult,
    LLMPassageComparator,
    PassageComparatorProtocol,
)
from backend.app.verification.confidence_engine import calculate_confidence_score
from backend.app.verification.conflict_detector import ConflictAnalysis, ConflictDetector
from backend.app.verification.entity_resolver import (
    EntityResolver,
    EntityResolverProtocol,
)
from backend.app.verification.explainer import VerdictExplainer
from backend.app.verification.input_processor import (
    InputProcessor,
    InputProcessorProtocol,
)
from backend.app.verification.models import (
    ConfidenceBreakdown,
    EntityResolutionResult,
    EvidenceItem,
    ExtractedClaim,
    ProcessedInput,
    StanceEnum,
    VerdictEnum,
    VerdictResult,
)
from backend.app.verification.pipeline import (
    ClaimVerificationDetail,
    PipelineResult,
    PipelineStage,
    StageEvent,
    VerificationPipeline,
)
from backend.app.verification.query_builder import QueryBuilder, QueryPair
from backend.app.verification.retrieval import (
    EvidenceProvider,
    Passage,
    RetrievalOrchestrator,
    WikipediaProvider,
)
from backend.app.verification.source_quality import (
    SourceQualityBreakdown,
    SourceQualityEvaluator,
)
from backend.app.verification.temporal import TemporalAnalysis, TemporalAnalyzer
from backend.app.verification.verdict_engine import (
    calculate_recency_decay,
    evaluate_verdict,
)

__all__ = [
    "ProcessedInput",
    "ExtractedClaim",
    "EntityResolutionResult",
    "EvidenceItem",
    "StanceEnum",
    "VerdictEnum",
    "ConfidenceBreakdown",
    "VerdictResult",
    "InputProcessorProtocol",
    "InputProcessor",
    "ClaimExtractorProtocol",
    "LLMClaimExtractor",
    "EntityResolverProtocol",
    "EntityResolver",
    "calculate_recency_decay",
    "evaluate_verdict",
    "calculate_confidence_score",
    "Passage",
    "EvidenceProvider",
    "RetrievalOrchestrator",
    "WikipediaProvider",
    "QueryBuilder",
    "QueryPair",
    "SourceQualityBreakdown",
    "SourceQualityEvaluator",
    "PassageComparatorProtocol",
    "LLMPassageComparator",
    "ComparisonResult",
    "ConflictAnalysis",
    "ConflictDetector",
    "TemporalAnalysis",
    "TemporalAnalyzer",
    "VerdictExplainer",
    "PipelineStage",
    "StageEvent",
    "ClaimVerificationDetail",
    "PipelineResult",
    "VerificationPipeline",
]
