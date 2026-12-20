"""Local, one-shot ClamAV worker. Requires a dedicated least-privilege DB login."""
import hashlib
import os
import subprocess
import sys


def scan(content):
    if not 1 <= len(content) <= 10 * 1024 * 1024:
        return "error"
    try:
        result = subprocess.run(
            ["/usr/bin/clamscan", "--no-summary", "--fail-if-cvd-older-than=3",
             "--alert-encrypted=yes", "--alert-exceeds-max=yes", "-"],
            input=content, capture_output=True, timeout=60, check=False,
            env={"PATH": "/usr/bin:/bin", "LC_ALL": "C"},
        )
    except (subprocess.TimeoutExpired, OSError):
        return "error"
    if result.returncode == 1:
        return "blocked"
    if (result.returncode == 0 and not result.stderr.strip()
            and result.stdout.strip() == b"stdin: OK"):
        return "clear"
    return "error"


def run_once(conn):
    with conn.transaction():
        conn.execute("SET LOCAL idle_in_transaction_session_timeout = '90s'")
        conn.execute("SET LOCAL statement_timeout = '10s'")
        row = conn.execute("SELECT upload_id,file_bytes FROM atlas_app.next_document_scan()").fetchone()
        if not row:
            return "idle"
        upload_id, payload = row
        content = bytes(payload)
        verdict = scan(content)
        saved = conn.execute(
            "SELECT atlas_app.finish_document_scan(%s,%s,%s)",
            (upload_id, hashlib.sha256(content).digest(), verdict),
        ).fetchone()
        if not saved or saved[0] is not True:
            raise RuntimeError("Scan result not stored")
        return verdict


def main():
    import psycopg
    # Never fall back to the web application's database credentials.
    with psycopg.connect(os.environ["ATLAS_SCANNER_DSN"], connect_timeout=8,
                         sslmode="verify-full", autocommit=True) as conn:
        result = run_once(conn)
    print(result)
    return 1 if result == "error" else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:
        print("Document scan worker failed", file=sys.stderr)
        sys.exit(2)
