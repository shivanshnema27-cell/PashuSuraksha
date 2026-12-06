"""The 9 golden cases from docs/API_CONTRACT.md (C3). The Flutter app must pass the same cases."""
from pathlib import Path

import pytest

from app.services.triage import load_rules_csv, triage

RULES = load_rules_csv(Path(__file__).parent.parent / "data" / "triage_rules.csv")

CASES = [
    ("cow", ["fever", "mouth_blisters", "drooling"], 1, 0, "fmd", 0.625, "high", "isolate_animal"),
    ("buffalo", ["fever", "skin_lumps"], 1, 0, "lsd", 0.571, "high", "isolate_animal"),
    ("goat", ["abortion"], 1, 0, "brucellosis", 0.4, "medium", "avoid_milk_sale"),
    ("cow", ["sudden_death"], 1, 1, "anthrax", 0.5, "high", "do_not_open_carcass"),
    ("sheep", ["diarrhea"], 1, 0, None, 0.0, "low", "consult_vet"),
    ("cow", ["fever", "diarrhea", "weight_loss"], 1, 0, None, 0.0, "medium", "consult_vet"),
    ("goat", ["abortion"], 3, 0, "brucellosis", 0.4, "high", "avoid_milk_sale"),
    ("pig", ["fever", "mouth_blisters"], 1, 0, "fmd", 0.5, "high", "isolate_animal"),
    ("cow", ["fever", "breathing_difficulty"], 1, 0, "hs", 0.571, "high", "call_vet"),
]


@pytest.mark.parametrize("species,symptoms,sick,dead,disease,conf,risk,advice", CASES)
def test_golden(species, symptoms, sick, dead, disease, conf, risk, advice):
    out = triage(species, symptoms, sick, dead, RULES)
    assert out == {"risk": risk, "disease_guess": disease, "confidence": conf, "advice_key": advice}
