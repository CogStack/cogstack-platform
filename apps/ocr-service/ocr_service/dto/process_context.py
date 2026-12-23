from __future__ import annotations

from typing import Any, Literal

from PIL import Image
from pydantic import BaseModel, ConfigDict, Field, PrivateAttr

from ocr_service.utils.utils import TextChecks

OperationMode = Literal["OCR", "NO_OCR"]


class ProcessContext(BaseModel):
    """Holds per-request processing state for conversion and OCR steps.

    This model is internal to the processing pipeline and captures the mutable
    state shared between the document conversion and OCR stages.
    """

    model_config = ConfigDict(arbitrary_types_allowed=True)

    stream: bytes
    """Raw document bytes provided by the caller."""

    file_name: str
    """Normalized filename used for temp files and type inference."""

    file_type: object | None
    """Detected file type from the filetype library (or None if unknown)."""

    operation_mode: OperationMode = "OCR"
    """Whether this request may run OCR on images and rendered pages."""

    output_text: str = ""
    """Accumulated extracted/OCR'd text for the current request."""

    images: list[Image.Image] = Field(default_factory=list)
    """Image pages prepared for OCR (empty if not applicable)."""

    metadata: dict[str, Any] = Field(default_factory=dict)
    """Document metadata such as content-type, pages, confidence, and timing."""

    pdf_stream: bytes = b""
    """Intermediate PDF bytes used for downstream conversion/OCR."""

    _checks: TextChecks | None = PrivateAttr(default=None)
    """Lazy text-type detection cache. Initialized on first access."""

    def set_extracted_text(self, text: str, content_type: str) -> None:
        """Record direct text extraction, including a successfully parsed empty document."""
        self.output_text = text
        self.metadata.update({"content-type": content_type, "pages": 1, "ocr_skipped": True})

    @property
    def checks(self) -> TextChecks:
        """Return cached text-type checks for the current stream."""
        if self._checks is None:
            self._checks = TextChecks(self.stream)
        return self._checks
