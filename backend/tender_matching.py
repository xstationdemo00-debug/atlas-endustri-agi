"""Pure tender-matching rules for the original Atlas tenderMatches function.

No network, database, payment or notification writes. Inputs must come from
server-authorized, non-legacy records. The caller must enforce account and
record ownership, roles, and publication rules before exposing any result.
"""
from datetime import date, datetime
from zoneinfo import ZoneInfo

TENDER_CAPABILITIES = {
    "piping": ("pipework", "welding"),
    "welding": ("welding",),
    "machining": ("machining",),
    "mechanical_installation": ("assembly", "pipework"),
    "industrial_maintenance": ("welding", "assembly", "machining"),
    "coating": ("coating",),
    "structural_steel": ("structural_steel", "welding", "fabrication"),
    "industrial_equipment": ("fabrication", "assembly", "machining"),
    "material_supply": ("material_supply",),
    "construction": ("structural_steel", "fabrication"),
}
VERIFIED_TENDER_STATES = frozenset({"source_checked", "requirements_checked", "bid_eligible"})


def turkey_today():
    return datetime.now(ZoneInfo("Europe/Istanbul")).date()


def _strings(value):
    if not isinstance(value, (list, tuple)):
        return []
    return list(dict.fromkeys(item for item in value if isinstance(item, str) and item))


def _nonempty(value):
    return isinstance(value, str) and bool(value.strip())


def _valid_through(value, today):
    if not isinstance(value, str):
        return False
    try:
        parsed = date.fromisoformat(value)
    except ValueError:
        return False
    return value == parsed.isoformat() and parsed >= today


def active_subscription(subscription, company_id, today):
    """Only a matching, payment-verified, current and non-demo subscription."""
    return (
        isinstance(subscription, dict)
        and _nonempty(company_id)
        and subscription.get("company_id") == company_id
        and subscription.get("status") == "active"
        and subscription.get("payment_verified") is True
        and _nonempty(subscription.get("payment_verified_at"))
        and subscription.get("is_demo") is False
        and _valid_through(subscription.get("valid_until"), today)
    )


def eligible_company(company, subscriptions, today):
    """Business eligibility only; does not grant the caller access."""
    return (
        isinstance(company, dict)
        and company.get("is_demo") is False
        and company.get("verification_status") == "verified"
        and company.get("tender_alert_opt_in") is True
        and _nonempty(company.get("owner_email"))
        and _nonempty(company.get("created_by_id"))
        and isinstance(subscriptions, (list, tuple))
        and any(active_subscription(s, company.get("id"), today) for s in subscriptions)
    )


def eligible_tender(tender, today):
    """Require explicit verified state; unknown/malformed data fails closed."""
    return (
        isinstance(tender, dict)
        and tender.get("public_visible") is True
        and tender.get("is_demo") is False
        and isinstance(tender.get("verification_status"), str)
        and tender.get("verification_status") in VERIFIED_TENDER_STATES
        and _nonempty(tender.get("notice_reference"))
        and _valid_through(tender.get("deadline"), today)
    )


def match_tender(company, tender):
    """Return original capability score/reasons, or None for no common skills.

    Caller must independently check eligible_company and eligible_tender.
    Missing city values do not award a same-city bonus.
    """
    if not isinstance(company, dict) or not isinstance(tender, dict):
        return None
    own = set(_strings(company.get("capability_tags")))
    interests = set(_strings(company.get("tender_alert_interest_sectors")))
    sectors = _strings(tender.get("related_sectors"))
    required = _strings(tender.get("required_capabilities"))
    required = list(dict.fromkeys(required + [
        capability for sector in sectors for capability in TENDER_CAPABILITIES.get(sector, ())
    ]))
    common = [item for item in required if item in own]
    if not common:
        return None
    preferred = [sector for sector in sectors if sector in interests]
    same_city = _nonempty(company.get("city")) and company.get("city") == tender.get("city")
    score = min(100, 35 + min(3, len(common)) * 15 + (10 if preferred else 0) + (10 if same_city else 0))
    reasons = [", ".join(common)]
    if preferred:
        reasons.append("Tercih edilen sektör: " + ", ".join(preferred))
    if same_city:
        reasons.append("Aynı şehir")
    return {"score": score, "reasons": reasons}
