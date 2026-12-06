# PashuSuraksha — AI-Powered Livestock Disease Early-Warning System
Smart India Hackathon 2026 · Problem Statement **SIH26128** · Government of Maharashtra

A farmer, para-vet, vet or lab user reports a sick animal. AI triage rates the risk, the cloud finds outbreak clusters and scores village risk with weather, alerts go out in Marathi, Hindi and English, and officials watch everything on a website.
**Three parts, one backend:** an Android app that works offline or online, a toll-free number (IVR / SMS), and a website (web portal).

## Repository structure
```
pashusuraksha/
├── README.md                 you are here
├── CONTRIBUTING.md           branches, pull requests, rules  (READ THIS FIRST)
├── Makefile                  shortcuts: make backend-run, backend-test, website-run
├── backend/                  FastAPI + Supabase           owner: Shivansh
│   ├── app/                  main.py, config.py, routers/, services/ (triage.py works; alert_delivery.py + weather.py are Om's)
│   ├── data/                 triage_rules.csv, ivr_flow.yaml, ivr_prompts.csv, message_templates.csv, seed/   owner: Shourya
│   ├── scripts/  models/  tests/
│   └── .env.example  requirements.txt  pytest.ini
├── app/                      Flutter Android app          owner: Shreyansh
│   ├── assets/triage_rules.json   (generated from backend/data/triage_rules.csv)
│   └── lib/  test/           (run `flutter create .` once, see app/README.md)
├── website/                  Streamlit web portal         owner: Om
│   ├── Home.py  pages/  lib/  tests/
├── database/                 schema.sql (source of truth), migrations/
├── docs/
│   ├── API_CONTRACT.md       shared contract (source of truth)
│   ├── PROJECT_PLAN.md       3-month plan, roles, roadmap
│   ├── architecture.md
│   ├── team/                 one build spec per member (paste into your AI agent)
│   ├── testing/              test cases, bug log template   owner: Shourya
│   └── presentation/         SIH idea deck (.pptx and .pdf)
├── scripts/setup_github.sh   one-command GitHub setup (repo, branches, protection, collaborators)
└── .github/                  CI workflows, PR and issue templates, CODEOWNERS
```

## Who works where
| Member | Folder | Spec |
|---|---|---|
| Shivansh (lead) | `backend/` (routers, services, scripts, tests), `database/` | `docs/team/README_Shivansh.md` |
| Shreyansh | `app/` | `docs/team/README_Shreyansh.md` |
| Om | `website/`, `backend/app/services/alert_delivery.py`, `weather.py` | `docs/team/README_Om.md` |
| Shourya | `backend/data/`, `docs/testing/`, `docs/presentation/`, telephony docs | `docs/team/README_Shourya.md` |

## Quick start
```bash
git clone <repo-url> && cd pashusuraksha
git checkout develop
```
- **Backend:** `cd backend && pip install -r requirements.txt && cp .env.example .env && pytest -q && uvicorn app.main:app --reload`
- **Website:** `cd website && pip install -r requirements.txt && streamlit run Home.py`
- **App:** `cd app && flutter create --platforms=android --org in.pashusuraksha --project-name pashusuraksha .`
- **Database:** run `database/schema.sql` in the Supabase SQL editor.

## Rules in one minute
1. Work on your own branch (`yourname/topic`), open a pull request into `develop`, Shivansh reviews within 24 hours.
2. `docs/API_CONTRACT.md` and `database/schema.sql` are the source of truth. Never rename a field, code or endpoint without telling the whole team and changing the contract first.
3. Never commit secrets (`.env`, keys). Use `.env.example` for names only.
4. Feature freeze at the end of Week 9. Weeks 10 to 12 are testing, polish and the demo.
More in `CONTRIBUTING.md`.
