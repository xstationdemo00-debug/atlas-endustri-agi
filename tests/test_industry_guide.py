import os
import sys
from pathlib import Path
from uuid import uuid4

os.environ["ATLAS_DEV_SQLITE"] = "1"
os.environ["ATLAS_DEV_SQLITE_PATH"] = "/tmp/atlas_guide_test_" + uuid4().hex + ".sqlite3"
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient
from backend.app import GUIDE_RATELIMIT, app

client = TestClient(app)
ALLOWED_ORIGIN = "https://atlas-endustri-orijinal-arayuz.onrender.com"


def setup_function():
    GUIDE_RATELIMIT.clear()


def test_industry_guide_keyword_routes_and_turkish_casing():
    cases = [
        ("İŞÇİ HAKLARI ve SGK güvencesi nedir?", "/calisan-haklari"),
        ("İHALE İLANLARI nereden görülür?", "/ihaleler"),
        ("Firma doğrulama ve vergi levhası süreci nasıl?", "/firma-kayit"),
        ("Sistem nasıl çalışır, nereden başlamalıyım?", "/nasil-calisir"),
        ("İnsan desteği ile geri arama alabilir miyiz?", "/destek"),
        ("Pilot paket fiyatı 2900 TL mi?", "/hizmetler#pilot-paket"),
        ("Tedarikçi bul ve teklif al", "/hizmetler#teklif"),
        ("MYK ve İSG belge ekranı nerede?", "/belgeler"),
        ("KVKK ve kişisel veri bilgilendirmesi", "/gizlilik"),
    ]
    for message, expected_link in cases:
        response = client.post(
            "/api/industry-guide",
            json={"message": message},
            headers={"Origin": ALLOWED_ORIGIN},
        )
        assert response.status_code == 200, message
        data = response.json()
        assert data["ok"] is True
        assert data["mode"] == "workflow"
        assert data["link"] == expected_link
        assert len(data["answer"]) >= 40
        assert response.headers.get("access-control-allow-origin") == ALLOWED_ORIGIN


def test_industry_guide_respects_auth_flag_without_trusting_client_admin():
    anon = client.post(
        "/api/industry-guide",
        json={"message": "Benzer imalat yapan firmaları eşleştir", "authenticated": False},
    )
    assert anon.status_code == 200
    assert anon.json()["link"] == "/hizmetler#teklif"

    member = client.post(
        "/api/industry-guide",
        json={"message": "Benzer imalat yapan firmaları eşleştir", "authenticated": True, "role": "admin"},
    )
    assert member.status_code == 200
    assert member.json()["link"] == "/dogrulanmis-ag"


def test_industry_guide_fallback_and_validation():
    fallback = client.post(
        "/api/industry-guide",
        json={"message": "Merhaba, paslanmaz tank imalatı hakkında sorum var"},
    )
    assert fallback.status_code == 200
    data = fallback.json()
    assert data["ok"] is True
    assert data["mode"] == "fallback"
    assert data["link"] == "/hizmetler#teklif"

    assert client.post("/api/industry-guide", json={"message": "a"}).status_code == 422
    assert client.post("/api/industry-guide", json={"message": " \x00\x07 "}).status_code == 422


def test_industry_guide_cors_and_rate_limit():
    preflight = client.options(
        "/api/industry-guide",
        headers={
            "Origin": ALLOWED_ORIGIN,
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "content-type",
        },
    )
    assert preflight.status_code == 200
    assert preflight.headers.get("access-control-allow-origin") == ALLOWED_ORIGIN

    blocked = client.options(
        "/api/industry-guide",
        headers={
            "Origin": "https://unexpected-origin.invalid",
            "Access-Control-Request-Method": "POST",
        },
    )
    assert blocked.status_code == 400
    assert blocked.headers.get("access-control-allow-origin") is None

    for _ in range(20):
        ok = client.post("/api/industry-guide", json={"message": "fiyat nedir"})
        assert ok.status_code == 200
    limited = client.post("/api/industry-guide", json={"message": "fiyat nedir"})
    assert limited.status_code == 429
