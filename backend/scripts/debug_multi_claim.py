import asyncio
import sys
from typing import List

from backend.app.verification.llm.factory import get_llm_provider
from backend.app.verification.pipeline import VerificationPipeline


async def run_and_print(text: str) -> None:
    llm = get_llm_provider()
    pipeline = VerificationPipeline(llm_provider=llm)
    result = await pipeline.run(text=text, job_id="debug-multi")

    print("=" * 80)
    print(f"INPUT: {text}")
    print(
        f"OVERALL: verdict={result.overall_verdict.value} "
        f"confidence={result.overall_confidence} "
        f"claims={result.claims_count} "
        f"(supported={result.supported_count}, "
        f"contradicted={result.contradicted_count}, "
        f"unsupported={result.unsupported_count})"
    )
    if result.warnings:
        print(f"WARNINGS: {result.warnings}")

    for cd in result.claim_details:
        print("-" * 80)
        print(f"[{cd.claim.id}] {cd.claim.original_claim}")
        if cd.claim.rewritten_claim and cd.claim.rewritten_claim != cd.claim.original_claim:
            print(f"  resolved: {cd.claim.rewritten_claim}")
        print(
            f"  verdict={cd.verdict_result.verdict.value} "
            f"conf={cd.verdict_result.confidence} "
            f"support={cd.verdict_result.support_score} "
            f"contra={cd.verdict_result.contradiction_score}"
        )
        print(f"  reason: {cd.verdict_result.reason}")
        print(f"  explanation: {cd.explanation}")
        print(f"  evidence ({len(cd.evidence_items)} items):")
        for ev in cd.evidence_items:
            quote_rejected = ev.explanation.startswith("[Quote Verification Failed]")
            quote_status = "REJECTED" if quote_rejected else "ACCEPTED"
            print(
                f"    - [{ev.stance.value}] qual={ev.source_quality:.3f} "
                f"quote={quote_status} | {ev.source_title} | {ev.source_url}"
            )
            print(f"      expl: {ev.explanation}")


async def main(texts: List[str]) -> None:
    for text in texts:
        await run_and_print(text)


if __name__ == "__main__":
    default_texts = [
        "The Earth orbits the Sun. The Sun is a planet. Humans only use 10% of their brains. Water boils at 100°C at sea level."
    ]
    args = sys.argv[1:]
    asyncio.run(main(args if args else default_texts))
