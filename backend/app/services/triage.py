"""Triage algorithm C3 (docs/API_CONTRACT.md). The phone and the server must give identical results."""
import csv
from dataclasses import dataclass
from pathlib import Path

RANK = {"low": 0, "medium": 1, "high": 2}
NAME = ["low", "medium", "high"]


@dataclass
class Rule:
    disease_code: str
    animal_types: set[str]
    required: list[str]
    optional: list[str]
    risk: str
    advice_key: str


def load_rules_csv(path: str | Path) -> list[Rule]:
    """Read data/triage_rules.csv (lists separated by ';')."""
    rules = []
    with open(path, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            rules.append(Rule(
                disease_code=row["disease_code"],
                animal_types=set(filter(None, row["animal_types"].split(";"))),
                required=list(filter(None, row["required_symptoms"].split(";"))),
                optional=list(filter(None, row["optional_symptoms"].split(";"))),
                risk=row["risk"],
                advice_key=row["advice_key"],
            ))
    return rules


def triage(species: str, symptoms: list[str], count_sick: int, count_dead: int, rules: list[Rule]) -> dict:
    sy = set(symptoms)
    matches = []
    for r in rules:
        if species in r.animal_types and all(s in sy for s in r.required):
            opt_hit = sum(1 for o in r.optional if o in sy)
            conf = round((len(r.required) + 0.5 * opt_hit) / (len(r.required) + 0.5 * len(r.optional)), 3)
            matches.append((conf, RANK[r.risk], len(r.required), r))
    if matches:
        matches.sort(key=lambda m: (-m[0], -m[1], -m[2], m[3].disease_code))
        conf, _, _, r = matches[0]
        disease, risk, advice = r.disease_code, r.risk, r.advice_key
    else:
        conf, disease, advice = 0.0, None, "consult_vet"
        risk = "medium" if len(sy) >= 3 else "low"
    if count_dead >= 1:
        risk = "high"
    elif count_sick >= 3:
        risk = NAME[min(2, RANK[risk] + 1)]
    return {"risk": risk, "disease_guess": disease, "confidence": conf, "advice_key": advice}
