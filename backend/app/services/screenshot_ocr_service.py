import io
import os
import threading
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
from PIL import ExifTags, Image, ImageEnhance, ImageOps

from backend.app.core.exceptions import ValidationException
from backend.app.core.logging import logger

MAX_IMAGE_SIZE_BYTES = 10 * 1024 * 1024  # 10 MB
MAX_IMAGE_PIXELS = 25_000_000  # 25 MP decompression-bomb guard
MIN_LOW_RES_WIDTH = 500

# Restrict PIL's internal decompression bomb limit globally for safe decoding
Image.MAX_IMAGE_PIXELS = MAX_IMAGE_PIXELS


class ScreenshotOcrService:
    """
    Real OCR and scoped image-integrity service for VERITAS Phase 3.
    Uses RapidOCR (Apache-2.0 PaddleOCR ONNX models) with EXIF normalization,
    low-resolution upscaling, rotation fallback, and strict security validation.
    """

    _ocr_instance: Optional[Any] = None
    _ocr_lock = threading.Lock()

    @classmethod
    def get_ocr_engine(cls):
        if cls._ocr_instance is None:
            from rapidocr_onnxruntime import RapidOCR

            cls._ocr_instance = RapidOCR()
        return cls._ocr_instance

    @staticmethod
    def validate_image_bytes(filename: str, content: bytes) -> Tuple[Image.Image, str]:
        """
        Validates file size, magic-byte signature, pixel-count limits, and safe decoding.
        Returns (normalized RGB PIL Image, detected format).
        """
        if not content or len(content) == 0:
            raise ValidationException("Uploaded image is empty.")

        if len(content) > MAX_IMAGE_SIZE_BYTES:
            raise ValidationException(
                f"Image size exceeds limit of {MAX_IMAGE_SIZE_BYTES // (1024 * 1024)}MB."
            )

        is_png = content.startswith(b"\x89PNG\r\n\x1a\n")
        is_jpeg = content.startswith(b"\xff\xd8\xff")
        is_webp = len(content) >= 12 and content[:4] == b"RIFF" and content[8:12] == b"WEBP"
        is_bmp = content.startswith(b"BM")

        if not (is_png or is_jpeg or is_webp or is_bmp):
            raise ValidationException(
                "Invalid image format. Supported formats: PNG, JPG, JPEG, WEBP, BMP."
            )

        try:
            probe = Image.open(io.BytesIO(content))
            probe.verify()
            img = Image.open(io.BytesIO(content))
            w, h = img.size
            if w <= 0 or h <= 0:
                raise ValidationException("Image has invalid zero dimensions.")
            if w * h > MAX_IMAGE_PIXELS:
                raise ValidationException(
                    f"Image resolution ({w}x{h}) exceeds maximum {MAX_IMAGE_PIXELS:,} pixel safety limit."
                )
            detected_fmt = img.format or "UNKNOWN"
            img.load()
            return img, detected_fmt
        except ValidationException:
            raise
        except Image.DecompressionBombError as bomb_err:
            raise ValidationException(f"Image rejected by decompression-bomb guard: {bomb_err}")
        except Exception as e:
            raise ValidationException(f"Corrupt or invalid image file: {e}")

    @staticmethod
    def _extract_exif_metadata(img: Image.Image) -> Dict[str, str]:
        meta: Dict[str, str] = {}
        try:
            exif = img.getexif()
            if not exif:
                return meta
            for tag_id, val in exif.items():
                name = ExifTags.TAGS.get(tag_id, str(tag_id))
                if name in ("Software", "Make", "Model", "DateTime", "DateTimeOriginal", "Orientation"):
                    meta[name] = str(val)[:120]
        except Exception:
            pass
        return meta

    @staticmethod
    def analyze_image_integrity(img: Image.Image, exif_meta: Dict[str, str]) -> Dict[str, Any]:
        """
        Experimental, non-accusatory image integrity inspection.
        Anomalies never prove misinformation or manipulation on their own.
        """
        indicators: List[str] = []
        software = exif_meta.get("Software", "")
        if any(tok in software.lower() for tok in ("photoshop", "gimp", "canva", "picsart", "illustrator")):
            indicators.append(f"EXIF Software tag references image editor: '{software}'.")

        w, h = img.size
        if w < 300 or h < 150:
            indicators.append(f"Low resolution ({w}x{h}px) may reduce OCR accuracy.")

        return {
            "experimental": True,
            "exif": exif_meta,
            "indicators": indicators,
            "disclaimer": (
                "Experimental metadata inspection only. Technical indicators do not prove "
                "manipulation, AI generation, or misinformation."
            ),
        }

    @staticmethod
    def _run_rapidocr(img: Image.Image) -> List[Dict[str, Any]]:
        with ScreenshotOcrService._ocr_lock:
            ocr = ScreenshotOcrService.get_ocr_engine()
            rgb = img.convert("RGB")
            rgb.thumbnail((2000, 2000), Image.Resampling.LANCZOS)
            arr = np.asarray(rgb)
            result, _ = ocr(arr)
            del arr, rgb
        blocks: List[Dict[str, Any]] = []
        if not result:
            return blocks
        for item in result:
            # item = [bbox_points, text, confidence]
            if not item or len(item) < 3:
                continue
            bbox_pts, text, conf = item[0], str(item[1]).strip(), float(item[2])
            if not text:
                continue
            xs = [float(p[0]) for p in bbox_pts]
            ys = [float(p[1]) for p in bbox_pts]
            blocks.append(
                {
                    "text": text,
                    "confidence": round(conf, 4),
                    "bbox": {
                        "xMin": round(min(xs), 1),
                        "yMin": round(min(ys), 1),
                        "xMax": round(max(xs), 1),
                        "yMax": round(max(ys), 1),
                    },
                }
            )
        # Sort top-to-bottom, then left-to-right (12px line band tolerance)
        blocks.sort(key=lambda b: (round(b["bbox"]["yMin"] / 12.0), b["bbox"]["xMin"]))
        return blocks

    @staticmethod
    def _reconstruct_text(blocks: List[Dict[str, Any]]) -> str:
        if not blocks:
            return ""
        lines: List[str] = []
        current_line: List[str] = []
        prev_y: Optional[float] = None
        prev_h: float = 16.0

        for b in blocks:
            y = b["bbox"]["yMin"]
            h = max(8.0, b["bbox"]["yMax"] - y)
            if prev_y is None or abs(y - prev_y) <= max(10.0, prev_h * 0.65):
                current_line.append(b["text"])
            else:
                lines.append(" ".join(current_line))
                if y - prev_y > max(24.0, prev_h * 1.8):
                    lines.append("")  # preserve paragraph break
                current_line = [b["text"]]
            prev_y = y
            prev_h = h

        if current_line:
            lines.append(" ".join(current_line))
        return "\n".join(lines).strip()

    @classmethod
    def process_screenshot(cls, filename: str, content: bytes) -> Dict[str, Any]:
        """
        Validates image, performs EXIF orientation normalization, runs RapidOCR
        (with low-res upscaling and rotation fallback), and returns structured OCR data.
        """
        raw_img, detected_fmt = cls.validate_image_bytes(filename, content)
        exif_meta = cls._extract_exif_metadata(raw_img)
        integrity = cls.analyze_image_integrity(raw_img, exif_meta)

        # Normalize EXIF rotation safely
        img = ImageOps.exif_transpose(raw_img).convert("RGB")
        width, height = img.size
        warnings: List[str] = []

        # Upscale & sharpen contrast slightly if low-resolution for better OCR
        work_img = img
        if width < MIN_LOW_RES_WIDTH:
            scale = min(3.0, float(MIN_LOW_RES_WIDTH) / max(1, width))
            work_img = img.resize(
                (int(width * scale), int(height * scale)),
                Image.Resampling.BICUBIC,
            )
            work_img = ImageEnhance.Contrast(work_img).enhance(1.25)
            warnings.append(
                f"Low-resolution image ({width}x{height}px) was upscaled for OCR; verify extracted text."
            )

        blocks = cls._run_rapidocr(work_img)

        # Rotation fallback (90, 270, 180) if initial orientation yielded no text
        if not blocks:
            for angle in (90, 270, 180):
                rotated = work_img.rotate(angle, expand=True)
                rot_blocks = cls._run_rapidocr(rotated)
                if rot_blocks:
                    blocks = rot_blocks
                    warnings.append(
                        f"Text was detected after rotating image by {angle} degrees."
                    )
                    break

        extracted_text = cls._reconstruct_text(blocks)
        avg_conf = (
            round(sum(b["confidence"] for b in blocks) / len(blocks), 4)
            if blocks
            else 0.0
        )

        if not extracted_text:
            warnings.append(
                "No readable text was detected in this image. Ensure text is clear, legible, and not cropped."
            )
        elif avg_conf < 0.75:
            warnings.append(
                f"Average OCR confidence is low ({avg_conf * 100:.0f}%); please review extracted text before verifying."
            )

        word_count = len(extracted_text.split()) if extracted_text else 0
        limitations = (
            "OCR uses RapidOCR (PaddleOCR ONNX). Very blurry, stylized, handwritten, or "
            "heavily occluded text may contain recognition errors; review before verifying."
        )

        return {
            "extractedText": extracted_text,
            "wordCount": word_count,
            "imageWidth": width,
            "imageHeight": height,
            "format": detected_fmt,
            "confidence": avg_conf,
            "ocrEngine": "rapidocr_onnxruntime",
            "blocks": blocks,
            "warnings": warnings,
            "integrityAnalysis": integrity,
            "limitations": limitations,
        }
