import httpx
import pytest
from backend.app.verification.retrieval import (
    CrossrefProvider,
    OpenAlexProvider,
    PubMedProvider,
    RetrievalOrchestrator,
    WikipediaProvider,
    global_retrieval_cache,
)


@pytest.fixture(autouse=True)
def clear_cache():
    global_retrieval_cache.clear()
    yield
    global_retrieval_cache.clear()


@pytest.mark.asyncio
async def test_wikipedia_provider_mock():
    mock_payload = {
        "query": {
            "search": [
                {
                    "title": "Quantum computing",
                    "snippet": '<span class="searchmatch">Quantum</span> computing is a rapidly-emerging technology.',
                }
            ]
        }
    }

    transport = httpx.MockTransport(
        lambda request: httpx.Response(200, json=mock_payload)
    )
    async with httpx.AsyncClient(transport=transport) as client:
        provider = WikipediaProvider(client=client)
        passages = await provider.search("quantum computing", limit=2)

    assert len(passages) == 1
    assert passages[0].title == "Quantum computing"
    assert "https://en.wikipedia.org/wiki/Quantum_computing" == passages[0].url
    assert "Quantum computing is a rapidly-emerging technology." in passages[0].text_passage
    assert passages[0].provider == "wikipedia"


@pytest.mark.asyncio
async def test_openalex_provider_mock():
    mock_payload = {
        "results": [
            {
                "title": "Deep Residual Learning for Image Recognition",
                "doi": "https://doi.org/10.1109/cvpr.2016.90",
                "publication_date": "2016-06-01",
                "abstract_inverted_index": {
                    "Deeper": [0],
                    "neural": [1],
                    "networks": [2],
                    "are": [3],
                    "more": [4],
                    "difficult": [5],
                    "to": [6],
                    "train.": [7],
                },
                "primary_location": {"source": {"display_name": "IEEE CVPR"}},
            }
        ]
    }

    transport = httpx.MockTransport(
        lambda request: httpx.Response(200, json=mock_payload)
    )
    async with httpx.AsyncClient(transport=transport) as client:
        provider = OpenAlexProvider(client=client)
        passages = await provider.search("resnet", limit=1)

    assert len(passages) == 1
    assert "Deep Residual Learning" in passages[0].title
    assert "https://doi.org/10.1109/cvpr.2016.90" == passages[0].url
    assert passages[0].text_passage == "Deeper neural networks are more difficult to train."
    assert passages[0].published_date is not None
    assert passages[0].published_date.year == 2016


@pytest.mark.asyncio
async def test_crossref_provider_mock():
    mock_payload = {
        "message": {
            "items": [
                {
                    "title": ["CRISPR-Cas9 Genome Editing"],
                    "DOI": "10.1126/science.1258096",
                    "URL": "https://doi.org/10.1126/science.1258096",
                    "container-title": ["Science"],
                    "published-online": {"date-parts": [[2014, 11, 28]]},
                    "abstract": "<jats:p>A programmable dual-RNA-guided DNA endonuclease in adaptive bacterial immunity.</jats:p>",
                }
            ]
        }
    }

    transport = httpx.MockTransport(
        lambda request: httpx.Response(200, json=mock_payload)
    )
    async with httpx.AsyncClient(transport=transport) as client:
        provider = CrossrefProvider(client=client)
        passages = await provider.search("crispr", limit=1)

    assert len(passages) == 1
    assert passages[0].title == "CRISPR-Cas9 Genome Editing"
    assert passages[0].source_name == "Science"
    assert passages[0].url == "https://doi.org/10.1126/science.1258096"
    assert "<jats:p>" not in passages[0].text_passage


@pytest.mark.asyncio
async def test_pubmed_provider_mock():
    esearch_res = {"esearchresult": {"idlist": ["24403062"]}}
    esummary_res = {
        "result": {
            "24403062": {
                "title": "A systematic review of mRNA vaccine efficacy.",
                "source": "New England Journal of Medicine",
                "pubdate": "2020 Dec 31",
            }
        }
    }

    def mock_handler(request: httpx.Request) -> httpx.Response:
        if "esearch.fcgi" in str(request.url):
            return httpx.Response(200, json=esearch_res)
        elif "esummary.fcgi" in str(request.url):
            return httpx.Response(200, json=esummary_res)
        return httpx.Response(404)

    transport = httpx.MockTransport(mock_handler)
    async with httpx.AsyncClient(transport=transport) as client:
        provider = PubMedProvider(client=client)
        passages = await provider.search("mrna vaccine", limit=1)

    assert len(passages) == 1
    assert passages[0].url == "https://pubmed.ncbi.nlm.nih.gov/24403062/"
    assert "mRNA vaccine" in passages[0].title
    assert passages[0].published_date.year == 2020


@pytest.mark.asyncio
async def test_orchestrator_failure_isolation():
    class FailingProvider:
        provider_name = "failing_provider"

        async def search(self, query: str, limit: int = 5):
            raise ConnectionError("Network down for failing provider")

    mock_wiki = {
        "query": {
            "search": [
                {
                    "title": "General Relativity",
                    "snippet": "Einstein published general relativity in 1915.",
                }
            ]
        }
    }
    transport = httpx.MockTransport(lambda req: httpx.Response(200, json=mock_wiki))

    async with httpx.AsyncClient(transport=transport) as client:
        working_provider = WikipediaProvider(client=client)
        orchestrator = RetrievalOrchestrator(
            providers=[FailingProvider(), working_provider]
        )

        passages, warnings = await orchestrator.retrieve_for_query("Einstein relativity")

    # Working provider should still succeed despite the failing provider
    assert len(passages) == 1
    assert passages[0].title == "General Relativity"
    assert len(warnings) == 1
    assert "failing_provider" in warnings[0]
