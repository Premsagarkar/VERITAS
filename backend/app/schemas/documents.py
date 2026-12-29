from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class ScreenshotOcrResponse(BaseModel):
    extractedText: str = Field(..., description="Text extracted from screenshot/image via OCR")
    wordCount: int = Field(0, description="Total words extracted")
    imageWidth: int = Field(0, description="Image width in pixels")
    imageHeight: int = Field(0, description="Image height in pixels")
    format: Optional[str] = Field(None, description="Image format detected (PNG, JPEG, etc.)")
    confidence: float = Field(0.0, description="Mean OCR confidence across detected text blocks")
    ocrEngine: str = Field("rapidocr_onnxruntime", description="OCR engine used")
    blocks: List[Dict[str, Any]] = Field(default_factory=list, description="Detected OCR text blocks with bounding boxes")
    warnings: List[str] = Field(default_factory=list, description="OCR quality, rotation, or readability warnings")
    integrityAnalysis: Optional[Dict[str, Any]] = Field(None, description="Experimental metadata integrity indicators")
    limitations: Optional[str] = Field(None, description="Honest OCR limitations notice")
