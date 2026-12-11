from datetime import date
import unittest

from backend.tender_matching import (
    active_subscription, eligible_company, eligible_tender, match_tender,
)

TODAY = date(2026, 12, 1)
COMPANY = {
    "id": "synthetic-company", "created_by_id": "synthetic-user",
    "owner_email": "owner@example.invalid", "verification_status": "verified",
    "tender_alert_opt_in": True, "is_demo": False,
    "capability_tags": ["welding", "pipework", "fabrication"],
    "tender_alert_interest_sectors": ["piping"], "city": "Ankara",
}
SUB = {
    "company_id": "synthetic-company", "status": "active",
    "payment_verified": True, "payment_verified_at": "2026-11-01T12:00:00Z",
    "valid_until": "2026-12-01", "is_demo": False,
}
TENDER = {
    "public_visible": True, "is_demo": False, "verification_status": "source_checked",
    "notice_reference": "SYNTHETIC-1", "deadline": "2026-12-01",
    "required_capabilities": ["fabrication"], "related_sectors": ["piping"], "city": "Ankara",
}


class TenderMatchingTests(unittest.TestCase):
    def test_original_score_and_reasons(self):
        self.assertEqual(match_tender(COMPANY, TENDER), {"score": 100, "reasons": [
            "fabrication, pipework, welding", "Tercih edilen sektör: piping", "Aynı şehir",
        ]})

    def test_one_common_capability(self):
        self.assertEqual(match_tender({"capability_tags": ["welding"]}, {
            "related_sectors": ["welding"]}), {"score": 50, "reasons": ["welding"]})

    def test_no_common_capabilities(self):
        self.assertIsNone(match_tender(COMPANY, {"related_sectors": ["coating"]}))

    def test_duplicate_tags_do_not_inflate_score(self):
        self.assertEqual(match_tender({"capability_tags": ["welding", "welding"]}, {
            "required_capabilities": ["welding", "welding"], "related_sectors": ["welding"]})["score"], 50)

    def test_malformed_tags_fail_closed(self):
        self.assertIsNone(match_tender({"capability_tags": "welding"}, TENDER))
        self.assertIsNone(match_tender(COMPANY, {"related_sectors": "piping"}))

    def test_malformed_records_fail_closed(self):
        self.assertFalse(active_subscription(None, COMPANY["id"], TODAY))
        self.assertFalse(eligible_company(None, [SUB], TODAY))
        self.assertFalse(eligible_company(COMPANY, None, TODAY))
        self.assertFalse(eligible_company(COMPANY, [None], TODAY))
        self.assertFalse(eligible_tender(None, TODAY))
        self.assertFalse(eligible_tender({**TENDER, "verification_status": []}, TODAY))
        self.assertIsNone(match_tender(None, TENDER))

    def test_blank_city_no_bonus(self):
        self.assertEqual(match_tender({"city": "", "capability_tags": ["welding"]}, {
            "city": "", "required_capabilities": ["welding"]})["score"], 50)

    def test_subscription_inclusive_deadline(self):
        self.assertTrue(active_subscription(SUB, COMPANY["id"], TODAY))

    def test_subscription_negative_cases(self):
        for update in ({"status": "pending"}, {"status": "suspended"}, {"payment_verified": False},
                       {"payment_verified": "true"}, {"payment_verified_at": ""},
                       {"valid_until": "2026-11-30"}, {"valid_until": "2026-99-99"},
                       {"valid_until": "20261201"}, {"is_demo": True}, {"is_demo": None},
                       {"company_id": "different-company"}):
            with self.subTest(update=update):
                self.assertFalse(active_subscription({**SUB, **update}, COMPANY["id"], TODAY))

    def test_company_eligibility(self):
        self.assertTrue(eligible_company(COMPANY, [SUB], TODAY))
        self.assertFalse(eligible_company(COMPANY, [], TODAY))
        for update in ({"verification_status": "pending"}, {"tender_alert_opt_in": False},
                       {"is_demo": True}, {"owner_email": ""}, {"created_by_id": ""}):
            with self.subTest(update=update):
                self.assertFalse(eligible_company({**COMPANY, **update}, [SUB], TODAY))

    def test_tender_eligibility(self):
        for state in ("source_checked", "requirements_checked", "bid_eligible"):
            self.assertTrue(eligible_tender({**TENDER, "verification_status": state}, TODAY))
        for update in ({"public_visible": False}, {"is_demo": True}, {"verification_status": "unverified"},
                       {"verification_status": "unknown"}, {"verification_status": None},
                       {"notice_reference": ""}, {"deadline": "2026-11-30"}, {"deadline": "bad"}):
            with self.subTest(update=update):
                self.assertFalse(eligible_tender({**TENDER, **update}, TODAY))


if __name__ == "__main__":
    unittest.main()
