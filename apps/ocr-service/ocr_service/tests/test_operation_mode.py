import base64
import unittest
from io import BytesIO
from unittest.mock import patch
from zipfile import ZipFile

from fastapi import FastAPI
from fastapi.testclient import TestClient
from PIL import Image

from ocr_service.api.process import process_api
from ocr_service.processor.processor import Processor
from ocr_service.tests.utils_helpers import WSGIEnvironInjector, get_file


class TestOperationMode(unittest.TestCase):
    endpoints = ("/api/process", "/api/process_file")

    def setUp(self) -> None:
        app = FastAPI()
        app.include_router(process_api)
        app.add_middleware(WSGIEnvironInjector)
        self.processor = Processor()
        app.state.processor = self.processor
        self.client = TestClient(app)
        self.addCleanup(self.client.close)

    def test_mode_is_per_request_and_defaults_to_ocr(self) -> None:
        files = {"file": ("sample.png", get_file("docs/generic/pat_id_1.png"), "image/png")}
        for endpoint in self.endpoints:
            for mode in ("NO_OCR", None, "NO_OCR", "OCR"):
                with self.subTest(endpoint=endpoint, mode=mode):
                    params = {"OCR_OPERATION_MODE": mode} if mode else {}
                    response = self.client.post(endpoint, files=files, params=params)
                    self.assertEqual(response.status_code, 200)
                    result = response.json()["result"]
                    self.assertEqual(result["success"], "True")
                    if mode == "NO_OCR":
                        self.assertEqual(result["text"], "")
                        self.assertTrue(result["metadata"]["ocr_skipped"])
                    else:
                        self.assertTrue(result["text"])
                        self.assertNotIn("ocr_skipped", result["metadata"])

    def test_invalid_mode_is_rejected(self) -> None:
        for endpoint in self.endpoints:
            with self.subTest(endpoint=endpoint):
                response = self.client.post(
                    endpoint, params={"OCR_OPERATION_MODE": "INVALID"}, files={"file": ("test.txt", b"text")}
                )
                self.assertEqual(response.status_code, 422)
                self.assertEqual(response.json()["detail"][0]["loc"], ["query", "OCR_OPERATION_MODE"])

    def test_empty_documents_succeed_without_returning_markup(self) -> None:
        pdf = BytesIO()
        Image.new("RGB", (40, 40), "white").save(pdf, "PDF")
        documents = {
            "empty.pdf": pdf.getvalue(),
            "empty.xml": b"<doc/>",
            "empty.html": b"<html><body></body></html>",
            "empty.rtf": br"{\rtf1\ansi}",
            "whitespace.txt": b" \t\r\n",
        }
        for name, data in documents.items():
            with self.subTest(name=name):
                response = self.client.post(
                    "/api/process_file?OCR_OPERATION_MODE=NO_OCR", files={"file": (name, data)}
                )
                self.assertEqual(response.status_code, 200)
                result = response.json()["result"]
                self.assertEqual(result["text"], "")
                self.assertEqual(result["success"], "True")
                self.assertTrue(result["metadata"]["ocr_skipped"])
                self.assertNotIn("fallback_reason", result["metadata"])

    def test_no_ocr_preserves_embedded_text_and_footer(self) -> None:
        documents = [
            (b"<doc>Example</doc>", "Example"),
            (b"<html><body>Example</body></html>", "Example"),
            (br"{\rtf1\ansi Example}", "Example"),
            (get_file("docs/generic/pat_id_1.pdf"), "Bart Davidson"),
        ]
        for data, expected in documents:
            with self.subTest(prefix=data[:10]):
                payload = {"binary_data": base64.b64encode(data).decode(), "footer": {"id": 42}}
                response = self.client.post("/api/process?OCR_OPERATION_MODE=NO_OCR", json=payload)
                self.assertEqual(response.status_code, 200)
                result = response.json()["result"]
                self.assertIn(expected, result["text"])
                self.assertEqual(result["footer"], payload["footer"])
                self.assertTrue(result["metadata"]["ocr_skipped"])

    def test_office_fallback_distinguishes_empty_text_from_unreadable_archive(self) -> None:
        empty = BytesIO()
        with ZipFile(empty, "w") as archive:
            archive.writestr("word/document.xml", "<document><body/></document>")
        with patch.object(self.processor.converter, "_preprocess_doc", return_value=b""):
            for data, expected_status in ((empty.getvalue(), 200), (b"PK\x03\x04\x00broken", 500)):
                with self.subTest(expected_status=expected_status):
                    response = self.client.post(
                        "/api/process?OCR_OPERATION_MODE=NO_OCR", files={"file": ("sample.docx", data)}
                    )
                    self.assertEqual(response.status_code, expected_status)
                    result = response.json()["result"]
                    self.assertEqual(result["text"], "")
                    self.assertEqual(result["metadata"]["fallback_reason"], "no_pdf_produced")
                    self.assertEqual(result["metadata"].get("ocr_skipped", False), expected_status == 200)

    def test_no_ocr_does_not_hide_unsupported_documents(self) -> None:
        data = get_file("docs/invalid/word_enc_noerror.docx")
        response = self.client.post("/api/process?OCR_OPERATION_MODE=NO_OCR", files={"file": ("locked.docx", data)})
        self.assertEqual(response.status_code, 500)
        result = response.json()["result"]
        self.assertEqual(result["success"], "False")
        self.assertTrue(result["metadata"]["encrypted"])
        self.assertNotIn("ocr_skipped", result["metadata"])
