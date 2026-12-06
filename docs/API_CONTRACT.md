# Shared Contract (single source of truth for all four team members)

Do not change anything here without telling the whole team. If something is missing, add it here first, then code it.

## C1. Conventions
- Base URL (dev): `http://localhost:8000`; all paths below are relative to it. Format: JSON, UTF-8.
- Keys are `snake_case`. Timestamps are ISO-8601 UTC strings (`2026-12-01T06:30:00Z`). IDs are UUID strings.
- Enums: `risk` = `low|medium|high` · `source` = `app|ivr|sms|web` · `role` = `farmer|para_vet|vet|lab|officer|admin` · `language` = `mr|hi|en` · `lab status` = `collected|in_transit|received|result_ready`.
- Species codes: `cow, buffalo, goat, sheep, pig, poultry, other`.
- Symptom codes (14): `fever, mouth_blisters, drooling, not_eating, skin_lumps, limping, foot_lesions, nasal_discharge, diarrhea, abortion, swollen_udder, sudden_death, breathing_difficulty, weight_loss`.
- Disease codes: `fmd, lsd, brucellosis, anthrax, hs`.
- Advice keys: `isolate_animal, call_vet, avoid_milk_sale, do_not_open_carcass, vaccinate_herd, consult_vet, report_deaths`.
- Village code format `MH-PN-0012`; the IVR keypad uses only the last 4 digits (`short_code`, unique in the demo data).
- Auth header: `Authorization: Bearer <jwt>`. JWT (HS256) claims: `sub` (user id), `role`, `village_id`, `district_id`, `exp` (7 days).
- Error format for every error (HTTP 4xx/5xx):
```json
{ "error": { "code": "VALIDATION_ERROR", "message": "symptoms must be a list", "details": [ { "field": "symptoms", "issue": "required" } ] } }
```
  Codes: `VALIDATION_ERROR (422)`, `UNAUTHORIZED (401)`, `FORBIDDEN (403)`, `NOT_FOUND (404)`, `CONFLICT (409)`, `RATE_LIMITED (429)`, `SERVER_ERROR (500)`.
- Pagination for list endpoints: `?limit=50&offset=0` (max limit 200). Response: `{ "items": [...], "total": 123 }`.

## C2. Endpoints
Roles: F=farmer, P=para_vet, V=vet, L=lab, O=officer, A=admin.

### Auth
| Method and path | Request | Response | Roles |
|---|---|---|---|
| `POST /auth/send-otp` | `{ "phone": "9876543210" }` | `{ "sent": true }` (max 3 per phone per 10 min) | public |
| `POST /auth/verify-otp` | `{ "phone": "...", "otp": "123456" }` | `{ "token": "...", "user": { "id", "name", "role", "language", "village_id", "district_id" } }` | public |
| `GET /me` | none | the `user` object | all |
Demo mode (`DEMO_MODE=true`): OTP is always `123456`. A new phone number is created as `farmer` with `village_id = null` until profile is set: `PATCH /me { name, language, village_code }`.

### Reports
`POST /reports` (roles F,P,V,L,O,A)
```json
{ "client_id": "3f2b...uuid", "source": "app", "animal_type": "cow", "animal_tag": null,
  "symptoms": ["fever","mouth_blisters"], "count_sick": 2, "count_dead": 0,
  "village_code": "MH-PN-0012", "lat": 18.52, "lon": 73.85, "photo_urls": [], "notes": "",
  "phone_risk": "high", "created_at": "2026-12-01T06:30:00Z" }
```
Response `201`: `{ "report_id": "uuid", "risk": "high", "disease_guess": "fmd", "confidence": 0.625, "advice_key": "isolate_animal", "status": "new", "duplicate": false }`.
Same `client_id` again returns `200` with the same body and `"duplicate": true` (no second row).
`GET /reports?village_code=&district=&risk=&status=&source=&disease=&from=&to=&limit=&offset=` (O,A,V,P: own area only for V,P) → `{ items: [ReportOut], total }`.
`GET /reports/{id}` · `PATCH /reports/{id}` `{ "status": "assigned|visited|closed", "assigned_to": "uuid", "photo_urls": ["https://..."] }` (status and assignment: V,P,O,A; `photo_urls`: the reporter of that case).
`ReportOut` = all report columns + `village_name`, `village_code`, `reporter_name`.

### Sync (offline queue upload)
`POST /sync` (F,P,V,L)
```json
{ "items": [ { "type": "report", "client_id": "uuid", "data": { "...same body as POST /reports..." } },
             { "type": "animal", "client_id": "uuid", "data": { "ear_tag": "123456789012", "species": "cow", "sex": "female", "age_months": 36, "village_code": "MH-PN-0012" } },
             { "type": "vaccination", "client_id": "uuid", "data": { "animal_client_id": "uuid-or-null", "ear_tag": "123456789012", "vaccine": "fmd", "given_on": "2026-12-01", "next_due": "2027-06-01" } },
             { "type": "lab_sample", "client_id": "uuid", "data": { "report_client_id": "uuid", "sample_type": "blood", "collected_at": "2026-12-01T07:00:00Z" } } ] }
```
Response `200`: `{ "results": [ { "client_id": "uuid", "type": "report", "status": "ok|duplicate|error", "server_id": "uuid|null", "message": "" } ] }`
Rules: max 50 items per call. Items are processed in the order sent (the phone sends animals before vaccinations and reports before lab samples). One bad item never blocks the others. The phone sends `high` risk first.

### Photos
`POST /uploads/photo` multipart form field `file` (JPEG, max 1 MB) → `{ "url": "https://..." }` (stored in the Supabase Storage bucket `report-photos`, roles all). The app uploads after the report is synced, then calls `PATCH /reports/{id}` with `photo_urls`.

### Records
| Method and path | Notes | Roles |
|---|---|---|
| `GET /animals?village_code=&owner_id=&ear_tag=` | list (cached by the app) | F (own only), P,V,L,O,A |
| `POST /animals` | `{ client_id, ear_tag?, species, breed?, sex?, age_months?, village_code, owner_phone? }` → `AnimalOut` | P,V,A,F (own) |
| `GET /animals/{id}` | animal + vaccinations + last 10 reports | as above |
| `POST /vaccinations` | `{ client_id, animal_id, vaccine, given_on, next_due? }` | P,V,A |
| `GET /vaccinations?animal_id=&due_before=` | | P,V,O,A,F(own) |
| `GET /coverage?district=&village_code=` | from `v_vaccination_coverage` → `[ { village_code, animals, vaccinated } ]` | O,A,V |

### Lab
| Method and path | Notes | Roles |
|---|---|---|
| `POST /lab-samples` | `{ client_id, report_id, sample_type }` → `{ id, sample_code }` (`LS-YYYYMMDD-NNNN`) | P,V |
| `GET /lab-samples?status=&report_id=` | | V,L,O,A |
| `PATCH /lab-samples/{id}` | `{ "status": "in_transit|received|result_ready", "note": "", "result_positive": true, "result_disease": "fmd", "result_text": "" }` writes a `lab_sample_events` row | L,V,A |
Escalation: a sample not `received` within 48 h of `collected_at` is returned with `"overdue": true`.

### Alerts and map
| Method and path | Notes | Roles |
|---|---|---|
| `GET /map/risk?district=&block=` | `[ { village_code, name, lat, lon, cases_7d, nearby_cases_7d, weather_score, score, risk } ]` from `village_risk` | O,A,V |
| `GET /outbreaks?status=active` | `[ { id, disease_code, center_lat, center_lon, radius_km, case_count, first_case_at, last_case_at, risk, status } ]` | O,A,V,P |
| `PATCH /outbreaks/{id}` | `{ "status": "contained|closed" }` | O,A |
| `POST /alerts/send` | `{ "disease_code": "fmd", "risk": "high", "message_key": "alert_outbreak_high", "advice_key": "isolate_animal", "village_codes": ["MH-PN-0012"], "channels": ["sms","push","voice"], "outbreak_id": null }` → `{ "alert_id", "targets": 120, "queued": 240 }` | O,A |
| `GET /alerts?village_code=&since=` | alerts for the user's area (used by the app) → `[ { id, created_at, disease_code, risk, title, body, advice_key } ]` rendered in the user's language | all |
| `GET /alerts/templates` | `[ { key, language, channel, body } ]` (all message templates, for previews) | O,A |
| `POST /devices` | `{ "push_token": "..." }` | all |
| `GET /dashboard/summary?district=` | `{ active_outbreaks, cases_7d, high_risk_villages, pending_lab, overdue_lab, vaccination_coverage_pct, cases_by_day: [{date,count}], top_diseases: [{disease_code,count}] }` | O,A,V |

### IVR and SMS (toll-free number)
| Method and path | Notes |
|---|---|
| `POST /ivr/webhook` | Provider-neutral JSON in: `{ "call_id": "CA123", "caller": "9876543210", "digits": "1", "event": "start|digits|hangup" }`. JSON out: `{ "say_key": "ivr_ask_species", "language": "mr", "gather": { "num_digits": 1, "timeout_s": 6 }, "hangup": false, "sms_after": null }`. A thin adapter (`ivr_adapter_twilio.py`) converts Twilio form fields (`CallSid`, `From`, `Digits`) to this JSON and our JSON to TwiML. |
| `POST /sms/inbound` | Provider sends `{ "from": "9876543210", "body": "REP 0012 cow fever,mouth_blisters 2" }`. Format: `REP <village short_code> <species> <symptom,symptom,...> <count_sick>`. The backend replies by SMS with the case ID or a format-help message. |

## C3. Triage algorithm (the phone and the server MUST give identical results)
Input: `species`, `symptoms[]`, `count_sick`, `count_dead`, and the active rules (`triage_rules.json`, same content as the `triage_rules` table).
1. For each rule where `species` is in `animal_types` and every `required_symptoms` item is in `symptoms`:
   `confidence = (n_required + 0.5 * n_optional_matched) / (n_required + 0.5 * n_optional_total)`, rounded to 3 decimals.
2. If one or more rules match, choose the highest `confidence`. Ties: higher risk first, then the rule with more required symptoms, then alphabetical `disease_code`. Result: `disease_guess = rule.disease_code`, `risk = rule.risk`, `advice_key = rule.advice_key`.
3. If no rule matches: `disease_guess = null`, `confidence = 0`, `advice_key = "consult_vet"`, `risk = "medium"` when 3 or more symptoms are present, otherwise `"low"`.
4. Escalation (applied last): if `count_dead >= 1` then `risk = "high"`. Else if `count_sick >= 3` raise the risk by one level (low to medium, medium to high, high stays high).
Output: `{ risk, disease_guess, confidence, advice_key }`.
The server may add an ML model: if no rule matches and the model's top probability is 0.70 or more, set `disease_guess` to it, `risk = "medium"`, `triage_source = "model"`. A rule with risk `high` is never overridden by the model. The phone uses rules only.

Golden test cases (both implementations must pass all):
| # | species | symptoms | sick | dead | disease_guess | confidence | risk | advice_key |
|---|---|---|---|---|---|---|---|---|
| 1 | cow | fever, mouth_blisters, drooling | 1 | 0 | fmd | 0.625 | high | isolate_animal |
| 2 | buffalo | fever, skin_lumps | 1 | 0 | lsd | 0.571 | high | isolate_animal |
| 3 | goat | abortion | 1 | 0 | brucellosis | 0.400 | medium | avoid_milk_sale |
| 4 | cow | sudden_death | 1 | 1 | anthrax | 0.500 | high | do_not_open_carcass |
| 5 | sheep | diarrhea | 1 | 0 | null | 0.000 | low | consult_vet |
| 6 | cow | fever, diarrhea, weight_loss | 1 | 0 | null | 0.000 | medium | consult_vet |
| 7 | goat | abortion | 3 | 0 | brucellosis | 0.400 | high | avoid_milk_sale |
| 8 | pig | fever, mouth_blisters | 1 | 0 | fmd | 0.500 | high | isolate_animal |
| 9 | cow | fever, breathing_difficulty | 1 | 0 | hs | 0.571 | high | call_vet |

## C4. Cluster detection (backend, runs after every new report)
Run only if `disease_guess` is not null and `risk` is `medium` or `high`.
1. Call SQL `find_cluster_reports(report_id, 10, 5)` (same disease, within 10 km, within 5 days).
2. If `1 + number_returned >= 3`, find an active outbreak with the same `disease_code` whose center is within 10 km of this report. If found, add the report to `outbreak_reports`, update `case_count`, `last_case_at`, recompute center as the average of its reports. If not found, create a new outbreak (`risk = high`) and a `created_alert` (see C6).
3. Update `village_risk` for the report's village and for villages within 10 km.

## C5. Village risk score (backend + Om's weather module)
`score = min(100, cases_7d * 15 + nearby_cases_7d * 5 + weather_score)` where `cases_7d` = reports in this village in the last 7 days, `nearby_cases_7d` = reports in other villages within 10 km in the last 7 days, `weather_score` is 0 to 30.
`weather_score`: +15 if rain over the last 3 days plus tomorrow's forecast is 50 mm or more; +15 if average humidity is 80 percent or more. Risk: `score < 25` low, `25 to 59` medium, `60 or more` high.

## C6. Module interfaces between team members
| Owner | Module (path) | Interface |
|---|---|---|
| Om | `backend/app/services/alert_delivery.py` | `deliver_alert(alert_id: UUID) -> dict` loads `alert_targets`, finds users in those villages, picks each user's language, renders `message_templates`, creates `alert_deliveries` rows, sends via the SMS / push / voice provider, updates `status`. Returns `{ "queued": int, "sent": int, "failed": int }`. Shivansh's `POST /alerts/send` and the cluster service call it. |
| Om | `backend/app/services/weather.py` | `refresh_weather(village_ids: list[UUID] | None = None) -> int` (fills `weather_snapshots`, returns rows written) and `get_weather_score(village_id: UUID) -> int` (0 to 30, rule in C5). |
| Shivansh | `backend/app/services/risk.py` | `recompute_village_risk(village_id: UUID) -> None` calls `get_weather_score`. |
| Shourya | `backend/data/triage_rules.csv` | Columns in section Y1 of his README. Shivansh converts it to `triage_rules.json` and the `triage_rules` table with `scripts/build_rules.py`. |
| Shourya | `backend/data/ivr_flow.yaml` | Call flow definition. Shivansh's `services/ivr_flow.py` executes it. Format in section Y2 of Shourya's README. |
| Shourya | `backend/data/message_templates.csv`, `ivr_prompts.csv` | Loaded into `message_templates` and `ivr_prompts` by `scripts/seed.py`. |
| Shourya | `backend/data/seed/*.csv` | `villages.csv, users.csv, animals.csv, reports_demo.csv`. Loaded by `scripts/seed.py`. |
| Shivansh | HTTP API (C2) | Used by Shreyansh's app and Om's website. |

Placeholders in templates: `{disease} {village} {advice} {vet_phone}`. Template keys: `alert_outbreak_high, alert_outbreak_medium, advice_isolate_animal, advice_call_vet, advice_avoid_milk_sale, advice_do_not_open_carcass, advice_vaccinate_herd, advice_consult_vet, advice_report_deaths, sms_case_created, sms_case_status, sms_format_help`.
IVR prompt keys: `ivr_choose_language, ivr_ask_village, ivr_village_not_found, ivr_ask_species, ivr_ask_fever, ivr_ask_mouth_blisters, ivr_ask_not_eating, ivr_ask_skin_lumps, ivr_ask_limping, ivr_ask_sudden_death, ivr_ask_count_sick, ivr_ask_count_dead, ivr_confirm, ivr_case_id, ivr_goodbye, ivr_invalid`.

## C7. Environment variables (backend `.env`)
`DATABASE_URL` (Supabase Postgres connection string) · `SUPABASE_URL` · `SUPABASE_SERVICE_KEY` · `JWT_SECRET` · `DEMO_MODE=true` · `OPENWEATHER_API_KEY` · `SMS_PROVIDER=twilio|exotel|console` · `TWILIO_ACCOUNT_SID` · `TWILIO_AUTH_TOKEN` · `TWILIO_FROM_NUMBER` · `PUBLIC_BASE_URL` (for provider webhooks, e.g. an ngrok URL). `SMS_PROVIDER=console` prints messages instead of sending (use it for tests).
