from datetime import datetime, timezone

from backend.app.verification.retrieval.models import Passage
from backend.app.verification.source_quality import SourceQualityEvaluator


def test_source_quality_evaluator_classifications():
    evaluator = SourceQualityEvaluator()

    # Government source
    p_gov = Passage(
        source_name="CDC",
        title="COVID-19 Vaccine Guidance",
        url="https://www.cdc.gov/vaccines/covid-19",
        text_passage="Vaccines are safe and effective in preventing severe illness.",
        provider="web",
    )
    res_gov = evaluator.evaluate(p_gov, "COVID-19 vaccines are safe.")
    assert "Government Agency" in res_gov.source_type
    assert res_gov.authority_score >= 0.90
    assert res_gov.overall_quality >= 0.80
    assert "Government Agency" in res_gov.reliability_rationale

    # Nature peer-reviewed source
    p_nature = Passage(
        source_name="Nature",
        title="CRISPR gene editing mechanisms",
        url="https://www.nature.com/articles/s41586-021-03819-2",
        text_passage="We demonstrate high precision targeted genome editing.",
        provider="crossref",
        published_date=datetime.now(timezone.utc),
    )
    res_nature = evaluator.evaluate(p_nature, "CRISPR allows targeted genome editing.")
    assert "Scientific Organization" in res_nature.source_type or "Peer-Reviewed" in res_nature.source_type
    assert res_nature.authority_score >= 0.90
    assert res_nature.publication_quality >= 0.85

    # University academic source
    p_mit = Passage(
        source_name="MIT News",
        title="New solar cell efficiency breakthrough",
        url="https://news.mit.edu/2023/solar-cell-efficiency",
        text_passage="MIT researchers achieved 32 percent tandem solar efficiency.",
        provider="web",
    )
    res_mit = evaluator.evaluate(p_mit, "Solar cell efficiency reached 32 percent.")
    assert "Academic Institution" in res_mit.source_type
    assert res_mit.authority_score >= 0.90

    # General unknown blog
    p_blog = Passage(
        source_name="My Health Blog",
        title="Miracle Herb Cure",
        url="https://randomunverifiedblog123.com/cure",
        text_passage="This herb cures all diseases instantly.",
        provider="web",
    )
    res_blog = evaluator.evaluate(p_blog, "Herb cures disease.")
    assert res_blog.source_type == "General Web Source"
    assert res_blog.authority_score <= 0.50
    assert res_blog.overall_quality <= 0.60
