import pytest
from backend.app.verification.input_processor import InputProcessor


def test_input_processor_normalization():
    processor = InputProcessor(min_length=5, max_length=1000)
    raw = "  “Smart   quotes”   and\r\n\r\n\r\nem—dashes   with\u00a0non-breaking  spaces.  "
    res = processor.process(raw)

    assert res.normalized_text == '"Smart quotes" and\n\nem -- dashes with non-breaking spaces.'
    assert res.char_count == len(res.normalized_text)
    assert res.word_count > 5
    assert res.language == "en"


def test_input_processor_length_validation():
    processor = InputProcessor(min_length=10, max_length=50)

    # Too short
    with pytest.raises(ValueError, match="too short"):
        processor.process("Hi")

    # Too long
    with pytest.raises(ValueError, match="exceeds maximum"):
        processor.process("A" * 100)


@pytest.mark.parametrize(
    "text,expected_lang",
    [
        ("The quick brown fox jumps over the lazy dog and runs in the park.", "en"),
        ("El rápido zorro marrón salta sobre el perro perezoso en un parque.", "es"),
        ("Le renard brun rapide saute par dessus le chien paresseux dans un parc.", "fr"),
        ("Der schnelle braune Fuchs springt über den faulen Hund in den Wald.", "de"),
        ("भारत एक महान और सुंदर देश है जहाँ विभिन्न संस्कृतियाँ हैं।", "hi"),
        ("北京是中国的首都，拥有悠久的历史和丰富的文化。", "zh"),
    ],
)
def test_language_detection(text: str, expected_lang: str):
    processor = InputProcessor(min_length=5, max_length=1000)
    res = processor.process(text)
    assert res.language == expected_lang
