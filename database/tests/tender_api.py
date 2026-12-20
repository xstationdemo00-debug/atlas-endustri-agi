"""Check the Atlas tender API against the disposable PostgreSQL CI fixture."""

import os
from unittest.mock import patch

from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from backend.app import app
from backend.network import list_public_tenders

port = int(os.environ["ATLAS_TEST_POSTGRES_PORT"])
endpoint = f"127.0.0.1:{port}/postgres"
admin = create_engine(f"postgresql+psycopg://postgres:fixture-only-admin@{endpoint}")
reader = create_engine(f"postgresql+psycopg://atlas_reader:fixture-only-reader@{endpoint}")
with admin.begin() as con:
    con.execute(text("CREATE SCHEMA IF NOT EXISTS atlas_app"))
    con.execute(text("CREATE ROLE atlas_reader LOGIN PASSWORD 'fixture-only-reader'"))
    # Include extra fields in the fixture view to exercise the API allowlist.
    con.execute(text("""
      CREATE TABLE atlas_app.tender_fixture (
        id integer PRIMARY KEY, title text, buyer_name text, buyer_type text,
        opportunity_type text, notice_reference text, city text, country text,
        industry text, public_summary text, source_platform text, source_url text,
        deadline date, deadline_time text, deadline_passed boolean,
        required_capabilities text[], related_sectors text[],
        publication_checked_at timestamptz, qualification_checked boolean,
        contact_email text, published boolean
      );
      INSERT INTO atlas_app.tender_fixture
        (id,title,source_url,deadline,deadline_passed,contact_email,published)
      VALUES
        (1,'Future tender','https://example.invalid/1','2030-01-01',false,'private@example.invalid',true),
        (2,'Past tender','https://example.invalid/2','2020-01-01',true,'private@example.invalid',true),
        (3,'Unpublished tender','https://example.invalid/3','2030-01-01',false,'private@example.invalid',false);
      CREATE VIEW atlas_app.published_tenders AS
        SELECT * FROM atlas_app.tender_fixture WHERE published;
      GRANT USAGE ON SCHEMA atlas_app TO atlas_reader;
      GRANT SELECT ON atlas_app.published_tenders TO atlas_reader;
    """))
with reader.connect() as con:
    can_read_source = con.execute(text(
        "SELECT has_table_privilege(current_user, 'atlas_app.tender_fixture', 'SELECT')"
    )).scalar_one()
    assert not can_read_source
with patch("backend.network.get_engine", return_value=reader), TestClient(app) as client:
    assert [row["id"] for row in list_public_tenders(1)] == [1]
    origin = "https://atlas-endustri-orijinal-arayuz.onrender.com"
    response = client.get("/api/tenders", headers={"Origin": origin})
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == origin
    rows = response.json()["tenders"]
    assert [row["id"] for row in rows] == [1, 2]
    assert rows[0]["deadline"] == "2030-01-01"
    assert all("contact_email" not in row and "published" not in row for row in rows)
with patch("backend.network.get_engine", return_value=None), TestClient(app) as client:
    assert client.get("/api/tenders").status_code == 503
print("PostgreSQL → public tender API integration passed")
