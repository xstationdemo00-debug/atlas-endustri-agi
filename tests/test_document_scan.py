import hashlib
import subprocess
from unittest import TestCase
from unittest.mock import MagicMock, patch

from backend.document_scan import scan, run_once


class DocumentScanTests(TestCase):
    @patch("backend.document_scan.subprocess.run")
    def test_strict_result(self, run):
        for code, output, err, expected in [
            (0, b"stdin: OK\n", b"", "clear"),
            (0, b"", b"", "error"),
            (0, b"stdin: OK", b"warning", "error"),
            (1, b"blocked", b"", "blocked"),
            (2, b"stdin: OK", b"", "error"),
        ]:
            run.return_value = subprocess.CompletedProcess([], code, output, err)
            self.assertEqual(scan(b"sample"), expected)
            self.assertEqual(run.call_args.kwargs["input"], b"sample")
            self.assertNotIn("ATLAS_SCANNER_DSN", run.call_args.kwargs["env"])

    @patch("backend.document_scan.subprocess.run")
    def test_limits(self, run):
        self.assertEqual(scan(b""), "error")
        self.assertEqual(scan(b"x" * 10485761), "error")
        run.assert_not_called()
        for exc in (FileNotFoundError(), subprocess.TimeoutExpired("scan", 60)):
            run.side_effect = exc
            self.assertEqual(scan(b"sample"), "error")

    @patch("backend.document_scan.scan", return_value="blocked")
    def test_content_binding_and_closed_receipt(self, scanner):
        conn = MagicMock()
        conn.execute.return_value.fetchone.side_effect = [
            None, ("sample-id", b"sample"), (True,), ("sample-id", b"other"), (False,)
        ]
        self.assertEqual(run_once(conn), "idle")
        scanner.assert_not_called()
        self.assertEqual(run_once(conn), "blocked")
        self.assertEqual(conn.execute.call_args.args[1],
                         ("sample-id", hashlib.sha256(b"sample").digest(), "blocked"))
        with self.assertRaises(RuntimeError):
            run_once(conn)
