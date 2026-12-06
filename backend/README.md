# backend/  (owner: Shivansh; Om owns alert_delivery.py and weather.py; Shourya owns data/)
FastAPI + Supabase (PostgreSQL). Full spec: `../docs/team/README_Shivansh.md`.

```bash
cd backend
python -m venv .venv && source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env                                   # fill in your keys
uvicorn app.main:app --reload                          # http://localhost:8000/docs
pytest -q                                              # runs the 9 triage golden cases + health check
```
Database: run `../database/schema.sql` once in the Supabase SQL editor.

Already working: `/health`, `app/services/triage.py` (contract C3) with the golden tests.
Stubs to replace: `app/services/alert_delivery.py`, `app/services/weather.py`.
Data files (Shourya): `data/triage_rules.csv`, `ivr_flow.yaml`, `ivr_prompts.csv`, `message_templates.csv`, `seed/*.csv`. English starters are included; Marathi and Hindi rows are still to be added.
