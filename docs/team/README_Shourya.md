# PashuSuraksha — Build Spec for SHOURYA
**Smart India Hackathon 2026 · Problem Statement SIH26128 · Government of Maharashtra** · Duration: 3 months (12 weeks)

> **How to use this file with Claude:** paste this whole file into a new Claude chat (or Claude Project) and say:
> *"I am Shourya. Read this README fully. Build the work in my part step by step, in the order given. Use the exact file paths, field names, endpoints, codes and formulas from this README and its appendices. Do not change the contract. After each step, show the full code, the tests, and how to run them. If something is missing or unclear, ask me one question before guessing."*
> Work on **one step at a time**, run the tests, then move to the next step.

## What the whole project is (shared context, all four members)
PashuSuraksha is an early-warning system for livestock diseases. A farmer, para-vet, vet or lab user reports a sick animal; AI triage rates the risk; the cloud finds outbreak clusters, scores village risk with weather, and sends alerts; officials watch everything on a website.
**Three parts, one backend and one database:**
1. **Mobile app (Android)**: one app that works **offline or online** and syncs automatically. Flow: Login → Role-based home → Report a case → AI triage on the phone → Save on the phone → Sync when online → Result, alerts and status back in the app.
2. **Toll-free number (IVR / SMS)**: the app's own toll-free number, for farmers with any phone, and as a fallback when the app has no internet. It creates the same cases through the same backend.
3. **Website (web portal)**: official dashboard, live risk map with a weather layer, cases, outbreaks, alerts, lab tracking, vaccination coverage, exports.
**Backend**: FastAPI + Supabase (PostgreSQL). Roles: `farmer, para_vet, vet, lab, officer, admin`. Languages: Marathi (`mr`), Hindi (`hi`), English (`en`).

| Member | Owns | Main folder |
|---|---|---|
| Shivansh | Backend, database, AI triage, cluster detection, IVR engine, integration | `backend/` |
| Shreyansh | Flutter app (offline-first, sync) | `app/` |
| Om | Website, risk map, alert delivery, weather | `website/`, `backend/app/services/alert_delivery.py`, `weather.py` |
| Shourya | IVR flow and prompts, rules sheet, messages, test data, testing, presentation | `backend/data/`, tests, slides |

**This README is for: Shourya — Toll-free IVR / SMS, content, test data, testing, presentation. Your main work: `backend/data/` files, tests, slides.**
**Golden rules:** (1) the contract in Appendix A and the schema in Appendix B are the single source of truth; (2) never rename a field, code or endpoint; if a change is needed, tell the whole team first; (3) write tests; (4) one Git branch per person, pull requests reviewed by Shivansh; (5) no new features after the end of Week 9.

---

# README for SHOURYA — Toll-Free IVR / SMS, Content, Test Data, Testing, Presentation

## Y0. Your mission
You create the **content and data that every other part runs on**, build the **toll-free IVR call experience**, **test the whole system**, and prepare the **final presentation**. Almost everything you make is a file in a fixed format (below), so teammates can load it without changes. Follow the formats exactly, and use the codes in Appendix A section C1 (species, symptoms, diseases, advice keys). Appendix B shows the database tables your files are loaded into.
Work closely with **Shivansh** (rules, IVR engine) and **Om** (alerts). Ask early when something is unclear.

## Y1. Deliverable 1: symptom rules → `backend/data/triage_rules.csv`
One row per rule. Columns (exact header, comma separated, lists use `;`):
`disease_code,animal_types,required_symptoms,optional_symptoms,risk,advice_key,source`
Starting rows (already in the database seed; extend and verify them):
```
fmd,cow;buffalo;goat;sheep;pig,fever;mouth_blisters,drooling;limping;foot_lesions;not_eating,high,isolate_animal,DAHD/ICAR FMD guidelines
lsd,cow;buffalo,fever;skin_lumps,nasal_discharge;not_eating;weight_loss,high,isolate_animal,DAHD LSD guidelines
brucellosis,cow;buffalo;goat;sheep,abortion,fever;swollen_udder;limping,medium,avoid_milk_sale,DAHD brucellosis guidelines
anthrax,cow;buffalo;goat;sheep,sudden_death,fever;breathing_difficulty,high,do_not_open_carcass,DAHD anthrax guidelines
hs,cow;buffalo,fever;breathing_difficulty,drooling;not_eating;nasal_discharge,high,call_vet,DAHD HS guidelines
```
Tasks:
1. Check every rule against official sources (Department of Animal Husbandry and Dairying, ICAR, state animal husbandry department, NIVEDI). Put the real page or document name in `source`. Fix wrong symptoms.
2. You may add up to 2 more diseases (for example PPR in sheep and goats, black quarter). Each new disease needs a row in the `diseases` table (ask Shivansh to insert it with names in 3 languages) and uses only the 14 symptom codes in C1. If you need a new symptom, ask the team first.
3. Do not change the codes or the algorithm. The risk values are `low|medium|high` only.
4. Have a vet or a veterinary student review the file; record the reviewer's name in a comment file `triage_rules_review.md`.
5. Delivery: first version in Week 1, final in Week 3.

## Y2. Deliverable 2: IVR call flow → `backend/data/ivr_flow.yaml`
Shivansh's engine executes this file. Step types: `menu` (one digit, `options` maps digit to value), `yes_no` (1 yes, 2 no), `digits` (n digits), `confirm` (menu whose options map digits to a step name), `submit` (creates the case), `end` (hang up). `store` says where to keep the answer: `language`, `village_short_code`, `animal_type`, `symptom:<code>` (adds the code to the symptoms list when the answer is yes), `count_sick`, `count_dead`. `skip_if: known_caller` skips the step when the caller's phone is already registered (village and language are then taken from the user). Each step has at most 3 retries on invalid digits (the engine replays `ivr_invalid` then the prompt).
```yaml
version: 1
start: choose_language
steps:
  choose_language:
    type: menu
    prompt: ivr_choose_language        # played in Marathi, Hindi, English one after another
    all_languages: true
    store: language
    options: { "1": mr, "2": hi, "3": en }
    skip_if: known_caller
    next: ask_village
  ask_village:
    type: digits
    prompt: ivr_ask_village
    num_digits: 4
    store: village_short_code
    not_found_prompt: ivr_village_not_found
    skip_if: known_caller
    next: ask_species
  ask_species:
    type: menu
    prompt: ivr_ask_species            # 1 cow, 2 buffalo, 3 goat, 4 other
    store: animal_type
    options: { "1": cow, "2": buffalo, "3": goat, "4": other }
    next: ask_fever
  ask_fever:           { type: yes_no, prompt: ivr_ask_fever,           store: "symptom:fever",          next: ask_mouth_blisters }
  ask_mouth_blisters:  { type: yes_no, prompt: ivr_ask_mouth_blisters,  store: "symptom:mouth_blisters", next: ask_not_eating }
  ask_not_eating:      { type: yes_no, prompt: ivr_ask_not_eating,      store: "symptom:not_eating",     next: ask_skin_lumps }
  ask_skin_lumps:      { type: yes_no, prompt: ivr_ask_skin_lumps,      store: "symptom:skin_lumps",     next: ask_limping }
  ask_limping:         { type: yes_no, prompt: ivr_ask_limping,         store: "symptom:limping",        next: ask_sudden_death }
  ask_sudden_death:    { type: yes_no, prompt: ivr_ask_sudden_death,    store: "symptom:sudden_death",   next: ask_count_sick }
  ask_count_sick:      { type: digits, prompt: ivr_ask_count_sick, num_digits: 1, store: count_sick,     next: ask_count_dead }
  ask_count_dead:      { type: digits, prompt: ivr_ask_count_dead, num_digits: 1, store: count_dead,     next: confirm }
  confirm:
    type: confirm
    prompt: ivr_confirm                # "Press 1 to send your report, 2 to start again"
    options: { "1": submit, "2": ask_species }
  submit:  { type: submit, next: done }     # engine speaks ivr_case_id and sends the SMS
  done:    { type: end, prompt: ivr_goodbye }
```
Also draw the flow as a diagram (`ivr_flow.png`, draw.io or similar) for the slides. Rules for good IVR prompts: one question per prompt, under 10 seconds, always say the keys to press, offer "Press 9 to hear again", polite goodbye.

## Y3. Deliverable 3: IVR prompts → `backend/data/ivr_prompts.csv`
Header: `key,language,text,audio_url` (leave `audio_url` empty). One row per key and language (`mr`, `hi`, `en`). Keys (C6): `ivr_choose_language, ivr_ask_village, ivr_village_not_found, ivr_ask_species, ivr_ask_fever, ivr_ask_mouth_blisters, ivr_ask_not_eating, ivr_ask_skin_lumps, ivr_ask_limping, ivr_ask_sudden_death, ivr_ask_count_sick, ivr_ask_count_dead, ivr_confirm, ivr_case_id, ivr_goodbye, ivr_invalid` (16 keys, 48 rows).
English text to translate (keep the same meaning, spoken style, short):
| key | English |
|---|---|
| ivr_choose_language | For Marathi press 1. For Hindi press 2. For English press 3. |
| ivr_ask_village | Please enter your four digit village code. |
| ivr_village_not_found | We could not find that village code. Please try again. |
| ivr_ask_species | Which animal is sick? For cow press 1, buffalo press 2, goat press 3, other press 4. |
| ivr_ask_fever | Does the animal have fever? Press 1 for yes, 2 for no. |
| ivr_ask_mouth_blisters | Are there blisters in the mouth? Press 1 for yes, 2 for no. |
| ivr_ask_not_eating | Is the animal not eating? Press 1 for yes, 2 for no. |
| ivr_ask_skin_lumps | Are there lumps on the skin? Press 1 for yes, 2 for no. |
| ivr_ask_limping | Is the animal limping? Press 1 for yes, 2 for no. |
| ivr_ask_sudden_death | Did an animal die suddenly? Press 1 for yes, 2 for no. |
| ivr_ask_count_sick | How many animals are sick? Enter a number from 1 to 9. |
| ivr_ask_count_dead | How many animals have died? Enter 0 if none. |
| ivr_confirm | Press 1 to send your report. Press 2 to start again. |
| ivr_case_id | Your report is registered. Your case number is {case_id}. A vet will contact you. Keep sick animals separate from the others. |
| ivr_goodbye | Thank you. Goodbye. |
| ivr_invalid | Sorry, that was not a valid choice. |
Translate to Marathi (`mr`) and Hindi (`hi`) in simple spoken language that farmers use. Ask a native speaker to review. Placeholders like `{case_id}` stay unchanged.

## Y4. Deliverable 4: alert and advice messages → `backend/data/message_templates.csv`
Header: `key,language,channel,body`. Channels: `sms`, `push`, `voice`. Placeholders: `{disease} {village} {advice} {vet_phone}` (C6). SMS body under about 160 characters.
| key | channels | English text |
|---|---|---|
| alert_outbreak_high | sms, push, voice | ALERT: {disease} cases found near {village}. {advice} Call the vet: {vet_phone}. |
| alert_outbreak_medium | sms, push | Warning: possible {disease} near {village}. {advice} Vet: {vet_phone}. |
| advice_isolate_animal | sms, push, voice | Keep sick animals away from the herd and do not take them to the market. |
| advice_call_vet | sms, push, voice | Call your vet immediately. |
| advice_avoid_milk_sale | sms, push, voice | Do not sell or drink raw milk from affected animals. |
| advice_do_not_open_carcass | sms, push, voice | Do not open or touch the dead animal. Call the vet. |
| advice_vaccinate_herd | sms, push | Vaccinate all animals as advised by your vet. |
| advice_consult_vet | sms, push | Please consult your vet. |
| advice_report_deaths | sms, push | Report every death to the vet. |
| sms_case_created | sms | Your case {case_id} is registered. A vet will contact you. |
| sms_case_status | sms | Case {case_id} update: {status}. |
| sms_format_help | sms | To report send: REP <village code> <animal> <symptoms> <number sick>. Example: REP 0012 cow fever,mouth_blisters 2 |
Create rows for all three languages. The `{disease}` value is filled from the disease names (Marathi and Hindi names already in the database).
Also fill `symptoms.name_mr` and `symptoms.name_hi` and the `ivr`-friendly names in a file `symptom_names.csv` (`code,name_en,name_mr,name_hi`, 14 rows) and give it to Shivansh and Shreyansh (the app uses these for the symptom checkboxes).

## Y5. Deliverable 5: test data → `backend/data/seed/*.csv`
Files and headers (lists use `;`, dates are ISO):
- `villages.csv`: `village_code,name,block_code,block_name,district_code,district_name,lat,lon,population` — **20 villages in 2 districts** (for example Pune `PN` and Nashik `NS`); `village_code` like `MH-PN-0001`; **last 4 digits unique across all 20** (0001 to 0020); real latitude and longitude. Include the demo cluster villages:
```
MH-PN-0001,Wagholi,PN-B1,Haveli,PN,Pune,18.5800,73.9800,32000
MH-PN-0002,Lohegaon,PN-B1,Haveli,PN,Pune,18.5890,73.9170,28000
MH-PN-0003,Kesnand,PN-B1,Haveli,PN,Pune,18.6150,73.9700,9000
MH-PN-0004,Hinjewadi,PN-B2,Mulshi,PN,Pune,18.5912,73.7380,45000
MH-NS-0013,Sinnar,NS-B1,Sinnar,NS,Nashik,19.8458,73.9967,40000
```
  (The first three are within 10 km of each other; the others are far away.)
- `users.csv`: `phone,name,role,language,village_code,district_code` — 12 users: 1 admin, 2 officers (one per district), 2 vets, 2 para-vets, 1 lab, 4 farmers (languages mix `mr`, `hi`, `en`). Use fake phone numbers starting with `90000000` plus two digits (for example `9000000011`).
- `animals.csv`: `ear_tag,species,sex,age_months,owner_phone,village_code` — 50 animals, `ear_tag` = 12 digits, species mix cow/buffalo/goat.
- `reports_demo.csv`: `client_id,source,reporter_phone,village_code,animal_type,symptoms,count_sick,count_dead,lat,lon,days_ago,notes` — **30 reports**: 
  - **The cluster (needed for the demo):** 3 FMD reports (`fever;mouth_blisters;drooling`) in villages 0001, 0002 and 0003 within the last 3 days (`days_ago` 3, 2, 1).
  - 1 anthrax-like report (`sudden_death`, `count_dead` 1) in another district.
  - 5 brucellosis-like (`abortion`) in different villages.
  - 3 LSD-like (`fever;skin_lumps`).
  - 17 low or unclear cases (`diarrhea`, `weight_loss`, a single symptom).
  - Include 4 IVR and 3 SMS source reports. `client_id`: any UUID.
Check with Shivansh that `scripts/seed.py` loads everything without errors.

## Y6. Telephony setup (with Om and Shivansh)
1. Create a Twilio trial account (or Exotel). Buy or use the trial phone number. Verify your team's phone numbers (trial accounts only call or receive from verified numbers).
2. Expose the backend: run Shivansh's server and `ngrok http 8000`; put the https URL in `PUBLIC_BASE_URL`.
3. In the Twilio console set the number's "A call comes in" webhook to `POST {PUBLIC_BASE_URL}/ivr/twilio`. For SMS set the incoming message webhook to `POST {PUBLIC_BASE_URL}/sms/inbound`.
4. Call the number from a verified phone and walk through the flow; check the case appears on the dashboard.
5. Write a short `telephony_setup.md` with screenshots so any teammate can repeat it. Note for the PPT: a real national toll-free number (1800) and bulk SMS in India need telecom provider setup and DLT registration; the demo uses a trial number.

## Y7. Testing (start in Week 4; keep a shared bug sheet)
Bug sheet columns: `id, date, where (app|website|ivr|backend), steps to repeat, expected, actual, severity (blocker|major|minor), owner, status (open|fixed|verified)`.
Test cases (write results `pass|fail` in a sheet `test_results.xlsx`):
| ID | Area | Steps | Expected |
|---|---|---|---|
| T01 | App | Login with new phone, OTP 123456, set profile | Home opens; tiles match the role |
| T02 | App offline | Airplane mode, create report cow + fever + mouth_blisters | Result screen: fmd, high, red; saved as pending |
| T03 | App sync | Turn network on | Report appears on the website; status synced; no duplicate |
| T04 | App sync | Create 3 offline reports (low, high, medium), reconnect | High synced first |
| T05 | App | Kill the app during sync, reopen | Sync resumes; no duplicate |
| T06 | App | Switch language to Marathi and Hindi | All screens translated |
| T07 | App | Register animal by typing a 12-digit tag; enter a 11-digit tag | Valid saved; invalid rejected |
| T08 | App | Add vaccination with next due date | Reminder scheduled |
| T09 | App | Lab referral from a report | QR shown; sample appears in the website lab page after sync |
| T10 | IVR | Call, choose Marathi, enter village 0001, cow, answer yes to fever and mouth blisters, counts 1 and 0, confirm | Case ID spoken; SMS received; report with source ivr on website |
| T11 | IVR | Repeat in Hindi and English | Prompts in the right language |
| T12 | IVR | Press wrong keys 3 times | Polite goodbye, no crash, no broken case |
| T13 | IVR | Hang up in the middle | No partial case created |
| T14 | IVR | Unknown village code | Village-not-found prompt, retry works |
| T15 | SMS | Send `REP 0001 cow fever,mouth_blisters 2` | Case created; reply SMS with case number |
| T16 | SMS | Send `hello` | Format help reply |
| T17 | Cluster | Load the 3 demo FMD reports | One outbreak; one automatic alert; map circle shown |
| T18 | Alerts | Send a manual alert from the website to 2 villages | Messages in each user's language in the delivery log |
| T19 | Map | Toggle weather layer (demo weather mode) | Cluster villages turn redder with weather on |
| T20 | Roles | Login as farmer on the website; call a protected API | Blocked with a friendly message / 403 |
| T21 | Lab | Move a sample to received then result_ready | Timeline updated; overdue flag clears |
| T22 | Export | Download Excel and CSV | Files open and match the screen |
| T23 | Weak network | Real phone on slow data | App stays usable; sync completes later |
Regression: after each round of bug fixes, repeat all failed tests and T02, T03, T10, T17.
Phone-vs-server check: run the 9 golden triage cases from Appendix A C3 in the app and by posting to the API; results must match exactly.

## Y8. Presentation (Week 11 and 12)
- **PPT:** use the SIH template (6 slides max including the title page; upload as PDF). The current deck `SIH26128_PashuSuraksha_Idea_PPT` is the base. Add final screenshots (app triage result, website map, IVR flow, alert message) and check that all claims in the deck match what was built. Fill in Team ID and Team Name.
- **Demo video (2 to 3 minutes):** 1) farmer calls the toll-free number; 2) case appears in the app of the para-vet (syncs after being offline); 3) three FMD cases form a cluster; 4) alert arrives in Marathi; 5) the map turns red and the weather layer shows the risk spreading.
- **Demo script:** one page with who does what and exact clicks, plus a backup plan (screen recording) if the network fails.
- **Q and A sheet:** answers to likely questions: how offline sync works, accuracy of the AI (rules plus model, vet verification), data privacy (roles, encryption), how it connects to Bharat Pashudhan (ear-tag ID), cost and scaling, why IVR matters.
- **User guide (2 pages):** how a farmer reports by call, SMS or app; how a vet uses the app; how an officer uses the website.

## Y9. Acceptance (you are done when)
- [ ] `triage_rules.csv`, `symptom_names.csv`, `ivr_flow.yaml`, `ivr_prompts.csv`, `message_templates.csv` and all seed CSVs are in the repo, in the exact formats, and `seed.py` loads them without errors.
- [ ] The demo number answers in 3 languages and creates a case.
- [ ] All tests T01 to T23 are run and results recorded; no open blocker or major bug at the end of Week 11.
- [ ] Final PDF deck, demo video, demo script, Q and A sheet and user guide delivered by Week 12.

## Y10. Suggested prompts to give Claude
"Using this README, create `<file>` in the exact format of section <Y?>. Keep all codes from Appendix A C1. Give the full file content." For translations: "Translate these prompts to Marathi/Hindi in simple spoken language for farmers; keep placeholders unchanged; return the CSV rows."


---

# APPENDIX A — Shared Contract (same in all four READMEs)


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


---

# APPENDIX B — Database Schema (Supabase / PostgreSQL), run once in the SQL editor

```sql
-- =====================================================================
-- PashuSuraksha database schema  |  Supabase (PostgreSQL 15)
-- Run once in the Supabase SQL editor. The backend uses the SERVICE ROLE key
-- (bypasses RLS). RLS is enabled on every table with no public policies, so
-- direct anonymous access is denied by default.
-- =====================================================================
create extension if not exists pgcrypto;

-- ---------- ENUMS ----------
create type user_role       as enum ('farmer','para_vet','vet','lab','officer','admin');
create type risk_level      as enum ('low','medium','high');
create type report_source   as enum ('app','ivr','sms','web');
create type case_status     as enum ('new','assigned','visited','closed');
create type lab_status      as enum ('collected','in_transit','received','result_ready');
create type alert_channel   as enum ('sms','push','voice');
create type delivery_status as enum ('queued','sent','failed');
create type outbreak_status as enum ('active','contained','closed');

-- ---------- HELPERS ----------
create or replace function set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

create or replace function haversine_km(lat1 double precision, lon1 double precision,
                                        lat2 double precision, lon2 double precision)
returns double precision language sql immutable as $$
  select 2 * 6371 * asin(sqrt(
      power(sin(radians(lat2 - lat1) / 2), 2) +
      cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lon2 - lon1) / 2), 2)));
$$;

-- ---------- GEOGRAPHY ----------
create table districts (
  id    uuid primary key default gen_random_uuid(),
  code  text unique not null,                 -- e.g. 'PN'
  name  text not null,
  state text not null default 'Maharashtra'
);
create table blocks (
  id          uuid primary key default gen_random_uuid(),
  district_id uuid not null references districts(id),
  code        text unique not null,
  name        text not null
);
create table villages (
  id           uuid primary key default gen_random_uuid(),
  village_code text unique not null check (village_code ~ '^MH-[A-Z]{2}-[0-9]{4}$'),  -- MH-PN-0012
  short_code   text generated always as (right(village_code, 4)) stored unique,       -- 0012, typed on IVR keypad
  name         text not null,
  block_id     uuid not null references blocks(id),
  district_id  uuid not null references districts(id),
  lat          double precision not null check (lat between -90 and 90),
  lon          double precision not null check (lon between -180 and 180),
  population   int,
  created_at   timestamptz not null default now()
);
create index idx_villages_district on villages(district_id);
create index idx_villages_block    on villages(block_id);

-- ---------- USERS AND AUTH ----------
create table users (
  id            uuid primary key default gen_random_uuid(),
  phone         text unique not null check (phone ~ '^[0-9]{10}$'),
  name          text,
  role          user_role not null default 'farmer',
  language      text not null default 'mr' check (language in ('mr','hi','en')),
  village_id    uuid references villages(id),     -- farmers, para-vets, vets: home area
  district_id   uuid references districts(id),    -- officers: area they manage
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  last_login_at timestamptz
);
create index idx_users_village on users(village_id);
create index idx_users_role    on users(role);

create table otp_codes (
  id         uuid primary key default gen_random_uuid(),
  phone      text not null,
  code_hash  text not null,                       -- sha256(code + JWT_SECRET)
  expires_at timestamptz not null,                -- now() + 5 minutes
  attempts   int not null default 0,              -- max 5
  used       boolean not null default false,
  created_at timestamptz not null default now()
);
create index idx_otp_phone on otp_codes(phone, created_at desc);

create table devices (                             -- push tokens
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references users(id) on delete cascade,
  push_token   text not null,
  platform     text not null default 'android',
  last_seen_at timestamptz not null default now(),
  unique (user_id, push_token)
);

-- ---------- REFERENCE DATA ----------
create table species (
  code    text primary key,                       -- cow, buffalo, goat, sheep, pig, poultry, other
  name_en text not null, name_mr text, name_hi text
);
create table symptoms (
  code    text primary key,                       -- fever, mouth_blisters, ...
  name_en text not null, name_mr text, name_hi text
);
create table diseases (
  code        text primary key,                   -- fmd, lsd, brucellosis, anthrax, hs
  name_en     text not null, name_mr text, name_hi text,
  is_zoonotic boolean not null default false,
  is_notifiable boolean not null default true,
  default_advice_key text
);
create table triage_rules (
  id                uuid primary key default gen_random_uuid(),
  version           int not null default 1,
  disease_code      text not null references diseases(code),
  animal_types      text[] not null,
  required_symptoms text[] not null,
  optional_symptoms text[] not null default '{}',
  risk              risk_level not null,
  advice_key        text not null,
  source            text,                         -- guideline URL or document name
  is_active         boolean not null default true,
  created_at        timestamptz not null default now()
);

-- ---------- ANIMALS ----------
create table animals (
  id         uuid primary key default gen_random_uuid(),
  client_id  uuid unique,                         -- id created on the phone (idempotency)
  ear_tag    text unique check (ear_tag ~ '^[0-9]{12}$'),
  species    text not null references species(code),
  breed      text,
  sex        text check (sex in ('male','female')),
  age_months int check (age_months >= 0),
  owner_id   uuid references users(id),
  village_id uuid not null references villages(id),
  is_alive   boolean not null default true,
  created_by uuid references users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index idx_animals_village on animals(village_id);
create index idx_animals_owner   on animals(owner_id);

-- ---------- REPORTS (CASES) ----------
create table reports (
  id                 uuid primary key default gen_random_uuid(),
  client_id          uuid unique not null,        -- idempotency key (phone UUID, or 'ivr:<call_id>' hashed to uuid)
  source             report_source not null,
  reporter_id        uuid references users(id),
  caller_phone       text,                        -- IVR / SMS reports
  call_id            text,
  village_id         uuid not null references villages(id),
  animal_id          uuid references animals(id),
  animal_type        text not null references species(code),
  animal_tag         text,
  symptoms           text[] not null default '{}',-- symptom codes
  count_sick         int not null default 1 check (count_sick >= 0),
  count_dead         int not null default 0 check (count_dead >= 0),
  lat                double precision not null,   -- IVR/SMS: village centroid
  lon                double precision not null,
  photo_urls         text[] not null default '{}',
  notes              text,
  risk               risk_level not null,
  disease_guess      text references diseases(code),
  confidence         numeric(4,3) not null default 0,
  triage_source      text not null default 'rules' check (triage_source in ('rules','model','phone')),
  phone_risk         risk_level,                  -- what the phone showed offline
  advice_key         text,
  status             case_status not null default 'new',
  assigned_to        uuid references users(id),
  created_at         timestamptz not null,        -- time on the device
  received_at        timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  check (count_sick + count_dead >= 1)
);
create index idx_reports_village_time on reports(village_id, created_at desc);
create index idx_reports_time         on reports(created_at desc);
create index idx_reports_risk         on reports(risk);
create index idx_reports_status       on reports(status);
create index idx_reports_disease_time on reports(disease_guess, created_at desc);
create index idx_reports_assigned     on reports(assigned_to);

-- ---------- VACCINATIONS ----------
create table vaccinations (
  id         uuid primary key default gen_random_uuid(),
  client_id  uuid unique,
  animal_id  uuid not null references animals(id),
  village_id uuid not null references villages(id),
  vaccine    text not null,                       -- 'fmd', 'lsd', 'brucellosis', 'hs', ...
  batch_no   text,
  given_on   date not null,
  next_due   date,
  given_by   uuid references users(id),
  created_at timestamptz not null default now()
);
create index idx_vacc_animal   on vaccinations(animal_id);
create index idx_vacc_next_due on vaccinations(next_due);

-- ---------- LAB ----------
create table lab_samples (
  id               uuid primary key default gen_random_uuid(),
  client_id        uuid unique,
  report_id        uuid not null references reports(id),
  sample_code      text unique not null,          -- printed as QR, e.g. 'LS-20261201-0042'
  sample_type      text not null check (sample_type in ('blood','swab','tissue','milk','other')),
  status           lab_status not null default 'collected',
  collected_by     uuid references users(id),
  collected_at     timestamptz not null default now(),
  received_at      timestamptz,
  result_positive  boolean,
  result_disease   text references diseases(code),
  result_text      text,
  updated_at       timestamptz not null default now()
);
create index idx_lab_report on lab_samples(report_id);
create index idx_lab_status on lab_samples(status);
create table lab_sample_events (
  id        bigserial primary key,
  sample_id uuid not null references lab_samples(id) on delete cascade,
  status    lab_status not null,
  note      text,
  by_user   uuid references users(id),
  at        timestamptz not null default now()
);

-- ---------- OUTBREAKS ----------
create table outbreaks (
  id            uuid primary key default gen_random_uuid(),
  disease_code  text not null references diseases(code),
  district_id   uuid references districts(id),
  center_lat    double precision not null,
  center_lon    double precision not null,
  radius_km     double precision not null default 10,
  case_count    int not null default 0,
  first_case_at timestamptz not null,
  last_case_at  timestamptz not null,
  risk          risk_level not null default 'high',
  status        outbreak_status not null default 'active',
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  closed_at     timestamptz
);
create index idx_outbreaks_status on outbreaks(status, disease_code);
create table outbreak_reports (
  outbreak_id uuid not null references outbreaks(id) on delete cascade,
  report_id   uuid not null references reports(id)   on delete cascade,
  primary key (outbreak_id, report_id)
);

-- ---------- ALERTS ----------
create table message_templates (                   -- SMS / push / voice-alert text, per language
  key      text not null,                         -- 'alert_outbreak_high'
  language text not null check (language in ('mr','hi','en')),
  channel  alert_channel not null,
  body     text not null,                         -- placeholders: {disease} {village} {advice} {vet_phone}
  primary key (key, language, channel)
);
create table ivr_prompts (                          -- IVR spoken prompts
  key       text not null,                        -- 'ivr_ask_species'
  language  text not null check (language in ('mr','hi','en')),
  text      text not null,                        -- used with text-to-speech
  audio_url text,                                 -- optional recorded audio
  primary key (key, language)
);
create table alerts (
  id           uuid primary key default gen_random_uuid(),
  outbreak_id  uuid references outbreaks(id),
  created_by   uuid references users(id),         -- null = automatic
  disease_code text references diseases(code),
  risk         risk_level not null,
  message_key  text not null,
  advice_key   text,
  created_at   timestamptz not null default now()
);
create table alert_targets (
  alert_id   uuid not null references alerts(id) on delete cascade,
  village_id uuid not null references villages(id),
  primary key (alert_id, village_id)
);
create table alert_deliveries (
  id                  uuid primary key default gen_random_uuid(),
  alert_id            uuid not null references alerts(id) on delete cascade,
  user_id             uuid references users(id),
  phone               text not null,
  channel             alert_channel not null,
  language            text not null,
  status              delivery_status not null default 'queued',
  provider_message_id text,
  error               text,
  created_at          timestamptz not null default now(),
  sent_at             timestamptz
);
create index idx_deliv_alert  on alert_deliveries(alert_id);
create index idx_deliv_user   on alert_deliveries(user_id, created_at desc);

-- ---------- WEATHER AND RISK ----------
create table weather_snapshots (
  id          uuid primary key default gen_random_uuid(),
  village_id  uuid not null references villages(id),
  obs_date    date not null,
  is_forecast boolean not null default false,
  rain_mm     numeric(6,2),
  humidity_pct numeric(5,2),
  temp_c      numeric(4,1),
  source      text not null default 'openweather',
  unique (village_id, obs_date, is_forecast)
);
create table village_risk (
  village_id        uuid primary key references villages(id),
  cases_7d          int not null default 0,
  nearby_cases_7d   int not null default 0,
  weather_score     int not null default 0 check (weather_score between 0 and 30),
  score             int not null default 0 check (score between 0 and 100),
  risk              risk_level not null default 'low',
  updated_at        timestamptz not null default now()
);

-- ---------- IVR / SMS ----------
create table ivr_sessions (
  id           uuid primary key default gen_random_uuid(),
  call_id      text unique not null,
  caller_phone text not null,
  language     text check (language in ('mr','hi','en')),
  step         text not null,
  answers      jsonb not null default '{}',
  report_id    uuid references reports(id),
  started_at   timestamptz not null default now(),
  ended_at     timestamptz
);

-- ---------- SYNC AND AUDIT ----------
create table sync_log (
  id         bigserial primary key,
  user_id    uuid references users(id),
  client_id  uuid not null,
  item_type  text not null check (item_type in ('report','animal','vaccination','lab_sample')),
  status     text not null check (status in ('ok','duplicate','error')),
  server_id  uuid,
  message    text,
  created_at timestamptz not null default now(),
  unique (client_id, item_type)
);
create table audit_log (
  id         bigserial primary key,
  user_id    uuid references users(id),
  action     text not null,                       -- 'login','create_report','send_alert',...
  entity     text,
  entity_id  text,
  meta       jsonb,
  at         timestamptz not null default now()
);

-- ---------- UPDATED_AT TRIGGERS ----------
create trigger trg_users_upd    before update on users        for each row execute function set_updated_at();
create trigger trg_animals_upd  before update on animals      for each row execute function set_updated_at();
create trigger trg_reports_upd  before update on reports      for each row execute function set_updated_at();
create trigger trg_lab_upd      before update on lab_samples  for each row execute function set_updated_at();
create trigger trg_outb_upd     before update on outbreaks    for each row execute function set_updated_at();

-- ---------- CLUSTER HELPER ----------
-- Returns earlier-or-equal reports with the same disease_guess within p_km and p_days of the given report.
create or replace function find_cluster_reports(p_report_id uuid, p_km double precision default 10, p_days int default 5)
returns table (report_id uuid, village_id uuid, distance_km double precision, created_at timestamptz)
language sql stable as $$
  select r2.id, r2.village_id, haversine_km(r1.lat, r1.lon, r2.lat, r2.lon), r2.created_at
  from reports r1
  join reports r2
    on r2.disease_guess = r1.disease_guess
   and r2.id <> r1.id
   and r2.created_at >= r1.created_at - make_interval(days => p_days)
   and haversine_km(r1.lat, r1.lon, r2.lat, r2.lon) <= p_km
  where r1.id = p_report_id and r1.disease_guess is not null;
$$;

-- ---------- DASHBOARD VIEWS ----------
create view v_cases_by_village_7d as
  select village_id, count(*) as cases_7d, bool_or(risk = 'high') as has_high
  from reports where created_at >= now() - interval '7 days' group by village_id;

create view v_vaccination_coverage as
  select a.village_id,
         count(distinct a.id) as animals,
         count(distinct v.animal_id) filter (where v.next_due is null or v.next_due >= current_date) as vaccinated
  from animals a left join vaccinations v on v.animal_id = a.id
  where a.is_alive group by a.village_id;

-- ---------- ROW LEVEL SECURITY (deny direct access) ----------
do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
  end loop; end $$;

-- ---------- REFERENCE SEED ----------
insert into species (code, name_en, name_mr, name_hi) values
 ('cow','Cow','गाय','गाय'), ('buffalo','Buffalo','म्हैस','भैंस'), ('goat','Goat','शेळी','बकरी'),
 ('sheep','Sheep','मेंढी','भेड़'), ('pig','Pig','डुक्कर','सूअर'), ('poultry','Poultry','कोंबडी','मुर्गी'),
 ('other','Other','इतर','अन्य');

insert into symptoms (code, name_en) values
 ('fever','Fever'), ('mouth_blisters','Blisters in mouth'), ('drooling','Drooling'), ('not_eating','Not eating'),
 ('skin_lumps','Lumps on skin'), ('limping','Limping'), ('foot_lesions','Sores on feet'),
 ('nasal_discharge','Nasal discharge'), ('diarrhea','Diarrhea'), ('abortion','Abortion'),
 ('swollen_udder','Swollen udder'), ('sudden_death','Sudden death'),
 ('breathing_difficulty','Difficulty breathing'), ('weight_loss','Weight loss');
-- name_mr / name_hi for symptoms: filled by Shourya (message sheet), then UPDATE here.

insert into diseases (code, name_en, name_mr, name_hi, is_zoonotic, default_advice_key) values
 ('fmd','Foot-and-Mouth Disease','लाळ्या खुरकूत','खुरपका-मुंहपका रोग',false,'isolate_animal'),
 ('lsd','Lumpy Skin Disease','लम्पी त्वचा रोग','लम्पी स्किन रोग',false,'isolate_animal'),
 ('brucellosis','Brucellosis','ब्रुसेलोसिस','ब्रुसेलोसिस',true,'avoid_milk_sale'),
 ('anthrax','Anthrax','अँथ्रॅक्स (काळपुळी)','एंथ्रेक्स',true,'do_not_open_carcass'),
 ('hs','Hemorrhagic Septicemia','घटसर्प','गलघोंटू',false,'call_vet');

insert into triage_rules (disease_code, animal_types, required_symptoms, optional_symptoms, risk, advice_key, source) values
 ('fmd','{cow,buffalo,goat,sheep,pig}','{fever,mouth_blisters}','{drooling,limping,foot_lesions,not_eating}','high','isolate_animal','DAHD / ICAR FMD guidelines'),
 ('lsd','{cow,buffalo}','{fever,skin_lumps}','{nasal_discharge,not_eating,weight_loss}','high','isolate_animal','DAHD LSD guidelines'),
 ('brucellosis','{cow,buffalo,goat,sheep}','{abortion}','{fever,swollen_udder,limping}','medium','avoid_milk_sale','DAHD brucellosis control guidelines'),
 ('anthrax','{cow,buffalo,goat,sheep}','{sudden_death}','{fever,breathing_difficulty}','high','do_not_open_carcass','DAHD anthrax guidelines'),
 ('hs','{cow,buffalo}','{fever,breathing_difficulty}','{drooling,not_eating,nasal_discharge}','high','call_vet','DAHD HS guidelines');

```
