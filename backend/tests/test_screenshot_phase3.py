import io
import os
from typing import List

import pytest
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from backend.app.core.exceptions import ValidationException
from backend.app.main import app
from backend.app.services.screenshot_ocr_service import (
    MAX_IMAGE_SIZE_BYTES,
    ScreenshotOcrService,
)


def _get_font(size: int = 24):
    for candidate in (
        r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\calibri.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ):
        if os.path.exists(candidate):
            return ImageFont.truetype(candidate, size=size)
    return ImageFont.load_default()


def _render_screenshot(
    lines: List[str],
    size: tuple[int, int] = (900, 320),
    font_size: int = 26,
    bg=(255, 255, 255),
    fg=(15, 23, 42),
    rotate_deg: int = 0,
    blur_radius: float = 0.0,
    fmt: str = "PNG",
) -> bytes:
    img = Image.new("RGB", size, color=bg)
    draw = ImageDraw.Draw(img)
    font = _get_font(font_size)
    y = 32
    for line in lines:
        draw.text((32, y), line, fill=fg, font=font)
        y += int(font_size * 1.65)
    if blur_radius > 0:
        img = img.filter(ImageFilter.GaussianBlur(radius=blur_radius))
    if rotate_deg:
        img = img.rotate(rotate_deg, expand=True)
    buf = io.BytesIO()
    img.save(buf, format=fmt)
    return buf.getvalue()


def test_ocr_single_and_multi_claim_screenshots_preserve_bboxes():
    png_bytes = _render_screenshot(
        [
            "Jupiter is the largest planet in our solar system.",
            "The Sun revolves around Earth.",
            "Antibiotics cure viral infections.",
        ],
        size=(960, 280),
        font_size=26,
    )
    res = ScreenshotOcrService.process_screenshot("claims.png", png_bytes)
    assert res["ocrEngine"] == "rapidocr_onnxruntime"
    assert res["format"] == "PNG"
    assert res["confidence"] > 0.70
    assert len(res["blocks"]) >= 3
    assert "bbox" in res["blocks"][0]
    lower = res["extractedText"].lower()
    assert "jupiter" in lower
    assert "sun" in lower and "revolves" in lower and "earth" in lower
    assert "antibiotics" in lower


def test_ocr_numerical_date_and_jpeg_format():
    jpg_bytes = _render_screenshot(
        ["In 1969, Apollo 11 landed humans on the Moon with 99.9% mission precision."],
        size=(1050, 180),
        font_size=26,
        fmt="JPEG",
    )
    res = ScreenshotOcrService.process_screenshot("apollo.jpg", jpg_bytes)
    assert res["format"] == "JPEG"
    lower = res["extractedText"].lower()
    assert "1969" in lower
    assert "apollo" in lower and "11" in lower


def test_ocr_rotated_and_low_res_blurry_screenshots():
    rot_bytes = _render_screenshot(
        ["Water boils at 100 degrees Celsius at sea level."],
        size=(840, 160),
        font_size=26,
        rotate_deg=90,
    )
    rot_res = ScreenshotOcrService.process_screenshot("rotated.png", rot_bytes)
    assert "water boils" in rot_res["extractedText"].lower()
    assert rot_res["confidence"] > 0.70

    low_bytes = _render_screenshot(
        ["Earth orbits the Sun once every 365 days."],
        size=(420, 90),
        font_size=15,
        blur_radius=0.6,
    )
    low_res = ScreenshotOcrService.process_screenshot("lowres.png", low_bytes)
    assert any("low-resolution" in w.lower() for w in low_res["warnings"])
    assert low_res["integrityAnalysis"]["experimental"] is True


def test_ocr_blank_image_reports_no_text_honestly():
    blank = Image.new("RGB", (600, 200), color=(240, 244, 248))
    buf = io.BytesIO()
    blank.save(buf, format="PNG")
    res = ScreenshotOcrService.process_screenshot("blank.png", buf.getvalue())
    assert res["extractedText"] == ""
    assert res["wordCount"] == 0
    assert any("no readable text" in w.lower() for w in res["warnings"])


def test_screenshot_security_validations_and_endpoint():
    # Empty
    with pytest.raises(ValidationException, match="empty"):
        ScreenshotOcrService.process_screenshot("empty.png", b"")

    # Spoofed signature
    with pytest.raises(ValidationException, match="Invalid image format"):
        ScreenshotOcrService.process_screenshot("fake.png", b"#!/bin/sh\necho pwned")

    # Corrupted PNG header
    with pytest.raises(ValidationException, match="Corrupt or invalid image"):
        ScreenshotOcrService.process_screenshot("corrupt.png", b"\x89PNG\r\n\x1a\ncorruptbytes")

    # Oversized upload
    with pytest.raises(ValidationException, match="exceeds limit"):
        ScreenshotOcrService.process_screenshot(
            "huge.png", b"\x89PNG\r\n\x1a\n" + b"0" * (MAX_IMAGE_SIZE_BYTES + 10)
        )

    # Decompression bomb / excessive pixel count (>25MP)
    bomb_img = Image.new("RGB", (6000, 5000), color="white")
    bomb_buf = io.BytesIO()
    bomb_img.save(bomb_buf, format="PNG")
    with pytest.raises(ValidationException, match="pixel safety limit|decompression-bomb"):
        ScreenshotOcrService.process_screenshot("bomb.png", bomb_buf.getvalue())

    # FastAPI endpoint auth & live OCR integration
    client = TestClient(app)
    png_bytes = _render_screenshot(["Jupiter is the largest planet in our solar system."])

    unauth = client.post(
        "/api/v1/screenshots/ocr",
        files={"file": ("test.png", png_bytes, "image/png")},
    )
    assert unauth.status_code == 401

    auth = client.post(
        "/api/v1/screenshots/ocr",
        headers={"Authorization": "Bearer mock-token-phase3"},
        files={"file": ("test.png", png_bytes, "image/png")},
    )
    assert auth.status_code == 200
    body = auth.json()
    assert "jupiter" in body["extractedText"].lower()
    assert body["ocrEngine"] == "rapidocr_onnxruntime"
    assert len(body["blocks"]) >= 1
