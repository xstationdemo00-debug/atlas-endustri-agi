"""CI only: run the actual scanner binary with an isolated, synthetic signature."""
import os
from pathlib import Path
import subprocess
import tempfile
from unittest.mock import patch

from backend.document_scan import scan

if os.environ.get("CI") != "true":
    raise RuntimeError("Disposable runner only")

binary_run = subprocess.run
with tempfile.TemporaryDirectory() as directory:
    marker = b"ATLAS_SYNTHETIC_DOCUMENT_TEST_77331"
    database = Path(directory, "atlas.ndb")
    database.write_text("AtlasFixture:0:*:" + marker.hex() + "\n", encoding="ascii")

    def fixture_run(argv, **kwargs):
        # Local .ndb fixtures do not have signed CVD freshness metadata.
        args = [arg for arg in argv if not arg.startswith("--fail-if-cvd-older-than=")]
        args.insert(1, "--database=" + str(database))
        result = binary_run(args, **kwargs)
        if result.returncode not in (0, 1):
            print("ClamAV fixture failed:", result.stderr.decode(errors="replace")[:500])
        return result

    with patch("backend.document_scan.subprocess.run", fixture_run):
        assert scan(b"Synthetic harmless text for Atlas tests.\n") == "clear"
        assert scan(marker + b"\n") == "blocked"
    print("ClamAV synthetic signature and benign input passed")
