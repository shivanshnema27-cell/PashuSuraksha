# PashuSuraksha — AI-Powered Livestock Disease Early-Warning System

**SIH 2026 | Problem Statement ID: SIH26128 | Government of Maharashtra | Software (MedTech / BioTech / HealthTech)**
*Efficient systems for early detection, prevention, and management of livestock diseases and animal health issues*

**Team:** Shivansh (lead, ML + backend) · Shreyansh (offline app) · Om (dashboard, maps, alerts) · Shourya (IVR, content, testing, presentation)
**Duration:** 3 months (12 weeks). This README describes what we build in these 3 months. Everything else is listed at the end as Future Scope.

---

## 1. Problem (in simple words)

A farmer's buffalo falls sick. The nearest vet or lab is 30–40 km away, so the farmer waits. By the time the disease is reported, it has already spread through the village.

| Problem | What happens today |
|---|---|
| Late reporting | Symptoms are reported after days, when containment is hard |
| Scattered data | Vaccination, treatment and lab records sit in different registers and offices |
| No big picture | Officials cannot see which village or block is at risk right now |
| Poor connectivity | Apps fail in villages with weak or no internet |

**Result:** more animal deaths, lower farmer income, higher risk of zoonotic diseases (e.g. brucellosis, anthrax).

## 2. Our Idea in One Line

> **A farmer reports a sick animal in about a minute (by phone call, or through the app, which works with or without internet), AI checks how serious it is, and officials see outbreak risk on a live map, including where it may spread next, before it spreads.**

## 3. Who Uses What

| User | Channel | App needed? | What they do |
|---|---|---|---|
| Farmer (any phone) | Toll-free IVR / SMS | No | Calls, gives name, village and symptoms by voice or keypad; a case is created |
| Farmer with a smartphone, para-vet, field vet, lab staff | **Mobile app (one app, works offline or online)** | Yes | Full symptom form, on-phone AI triage, animal records, vaccination, lab referral; usable with or without internet and syncs automatically when the network returns |
| District / state officials | Web dashboard | No | Live risk map, outbreaks, alerts, lab status, reports |

All three feed the **same cloud database**. Example: a farmer's IVR call creates a case, the para-vet completes the full report in the app (even offline), and officials see it on the dashboard after sync.

## 4. How It Works

```
 1. REPORT            2. TRIAGE             3. SYNC              4. DETECT
 IVR call /      ──▶  Rules + ML       ──▶  Offline queue   ──▶  Cloud finds
 App form             (phone / cloud)       uploads to cloud     clusters
                                                                    │
                      7. RECORD             6. ACT               5. ALERT
                      Health record   ◀──   Vet visit, lab  ◀──  SMS / push
                      updated               sample, treatment    officials & farmers
```

## 5. What We Build in 3 Months

### 5.1 Core features (Must build — live in the demo)

| # | Feature | What it does |
|---|---|---|
| 1 | **Offline-first app** | Report form, local save, on-phone triage, animal records, auto-sync queue (priority first, retry on failure) |
| 2 | **Database + API** | Supabase (PostgreSQL) with users, animals, reports, vaccinations, lab samples, alerts |
| 3 | **Triage engine** | Veterinary rules + simple scikit-learn model for 3–5 diseases (FMD, Lumpy Skin Disease, Brucellosis): Low / Medium / High risk |
| 4 | **Cluster detection** | Flags an outbreak when 3+ similar cases appear within about 10 km and 5 days |
| 5 | **Official dashboard** | Live risk map (village / block / district), outbreak list, case details |
| 6 | **Alerts** | SMS / push to officials and nearby farmers in Marathi, Hindi, English, targeted by area |
| 7 | **IVR / SMS reporting** | Toll-free demo number; farmer reports symptoms by voice or keypad |

### 5.2 Offline mode (final, built first)

| Works with no internet | Why it matters |
|---|---|
| Fill the full symptom and mortality form (with photo and GPS) | Captures what a phone call cannot |
| AI triage on the phone | Instant Low / Medium / High result |
| Register animals, scan ear-tag QR | Builds the digital health record in the field |
| Record vaccinations and treatments | Vaccinate a village, log it later |
| View cached records of the area | History available during a visit |
| Local vaccination reminders | Notifications need no network |
| Auto-sync queue | Nothing is lost; uploads when the network returns |

### 5.3 Week-10 features (basic versions, to cover the problem statement)

- **Weather layer on the risk map:** rain and humidity from one weather API (IMD / OpenWeather) are combined with nearby cases and past outbreaks into a village risk score. Villages show green / yellow / red, giving a 7-day "likely to spread next" view. Example: Village A has 3 Lumpy Skin Disease cases, Village B has none but heavy rain is forecast, so B shows medium-to-high risk and the vet can vaccinate there first.
- **Vaccination records and reminders:** per animal, with due dates and coverage count.
- **Lab sample referral and tracking:** Collected → In transit → Received → Result, shown on the dashboard.

### 5.4 Tech stack

| Layer | Technology |
|---|---|
| Mobile app (offline-first) | Flutter / React Native with local storage + sync (Android) |
| Web dashboard | Streamlit or React + Leaflet / Folium maps |
| Backend | Python (FastAPI) |
| Database | Supabase (PostgreSQL) |
| AI / ML | scikit-learn + rules engine |
| IVR / SMS | Low-code telephony tool (Twilio / Exotel trial) |
| Weather | IMD / OpenWeather API |

### 5.5 Architecture

```
 Farmer (IVR / SMS)        Field worker (Offline app)        Officials (Web)
        │                           │                              │
        └───────────────┬───────────┴──────────────────────────────┘
                        ▼
      ┌──────────────── Backend (API) ────────────────┐
      │ Report intake · Triage (Rules + ML) · Sync     │
      │ Cluster detection · Alerts · Lab workflow      │
      └───────┬─────────────────┬─────────────┬───────┘
              ▼                 ▼             ▼
          Database         Risk map       Weather API +
          (Supabase)       + scoring      past disease data
```

## 6. 3-Month Roadmap and Work Division

### Team roles

| Member | Role | Owns |
|---|---|---|
| **Shivansh** | Lead, ML, backend | Database, API, triage model, cluster detection, integration, deployment |
| **Shreyansh** | App developer | Offline app, on-phone triage, sync queue, photo + GPS |
| **Om** | Dashboard, maps, alerts | Dashboard, risk map, weather layer, SMS/push alerts, lab screens |
| **Shourya** | IVR, content, testing, presentation | IVR/SMS flow, language templates, symptom-rule data, test data, testing, PPT and demo video |

### Month 1 (Weeks 1–4): Foundation
**Goal:** one report travels from the app to the database.

| Member | Tasks |
|---|---|
| Shivansh | Week 1: repo, branches, API contract (JSON formats), database schema. Weeks 2–4: Supabase setup, API for create report / fetch / sync |
| Shreyansh | Week 1: app screens plan, choose local database. Weeks 2–4: login, report form, local storage, first sync to the API (start sync early) |
| Om | Week 1: dashboard layout. Weeks 2–4: dashboard skeleton, base map, list of reports from the database |
| Shourya | Week 1: collect symptoms and rules for 3–5 diseases from veterinary guidelines into a sheet. Weeks 2–4: IVR flow draft, alert templates (Marathi, Hindi, English), sample village and animal data |

**Milestone (Week 4):** a report entered in the app reaches the database and shows in the dashboard list.

### Month 2 (Weeks 5–8): Core Intelligence
**Goal:** a high-risk case shows on the map and triggers an alert.

| Member | Tasks |
|---|---|
| Shivansh | Triage rules + scikit-learn model, light version for the phone, cluster detection logic |
| Shreyansh | On-phone triage, sync queue with priority and retry, sync status icon, animal registration with QR scan |
| Om | Risk map with case markers and colors, outbreak list, alert service (SMS / push) with area targeting |
| Shourya | Build the IVR flow with the low-code tool, test data, test cases, test the IVR-to-backend link, log bugs |

**Milestone (Week 7):** a case appears on the map. **Week 8:** the cluster alert works.

### Month 3 (Weeks 9–12): Integration, Extras, Demo
**Goal:** full flow works, then polish and present.

| Weeks | Shivansh | Shreyansh | Om | Shourya |
|---|---|---|---|---|
| 9 | End-to-end integration, **feature freeze at end of week** | Sync status UI, photo capture | Alerts end-to-end | IVR connected to backend, full-flow test |
| 10 | Review, merge, deployment | Vaccination entry and reminders (basic) | Weather layer (rain + humidity), lab status screen | Test new features |
| 11 | Bug fixing, performance | Bug fixing, offline test in poor network | Bug fixing, dashboard polish | Full test round, final demo data |
| 12 | Demo flow rehearsal | Demo device setup | Demo dashboard setup | PPT, demo video, script (all review). **No new features** |

**Milestone (Week 9):** full flow works: report → triage → sync → map → alert. **Week 12:** demo runs smoothly 3 times in a row.

### Pairing and team rules
- Shourya pairs with Om on IVR and alerts, and with Shivansh on symptom data. Shivansh is the backup for the app and API.
- API contract in Week 1; use mock data so nobody waits for another module.
- Git: `main` stable, one branch per person, pull requests reviewed by Shivansh.
- Daily 10-minute sync: done, next, blockers. Shared task board: To Do, Doing, Review, Done.
- Done = works, tested by Shourya, merged, noted in the README.

## 7. Simplifications to Fit 3 Months

| Full idea | What we do now |
|---|---|
| Many diseases | 3–5 common diseases |
| Complex ML | Rules first, one simple scikit-learn model |
| Real IVR network | Low-code demo number |
| Real farm data | Realistic sample data |
| All platforms | Android only |
| All languages | Marathi, Hindi, English |

## 8. Risks and Handling

| Risk | What to do |
|---|---|
| Sync harder than expected | Start sync in Month 1; keep it simple (queue + retry) |
| Integration delays | API contract in Week 1, mock data |
| Too many features | Freeze scope at the end of Week 9 |
| A member blocked or absent | Pair tasks; weekly progress review |
| No real data | Public veterinary guidelines for rules, synthetic data for the demo |
| False alarms | Vet verification before major escalation |

## 9. Expected Impact

| Benefit | Outcome |
|---|---|
| Faster detection | Reporting delay cut from days to hours |
| Quicker containment | Early alerts reduce spread |
| Healthier herds | Better vaccination coverage, lower mortality |
| Farmer income | Fewer animal and milk-production losses |
| Human safety | Lower zoonotic disease risk |
| Better governance | Real-time data for state planning |

## 10. Demo Story

1. **Day 1:** Ramesh in Village A calls the toll-free number: *"My cow has fever, blisters in mouth, not eating."*
2. **Triage:** System flags **High risk, suspected Foot-and-Mouth Disease**.
3. **Alert:** The block vet is notified; Ramesh gets isolation advice.
4. **Day 2:** Two more cases nearby; the system detects a **cluster** and alerts the district officer.
5. **Prevention:** The map, with weather, shows Villages B and C as high risk. Vaccination and Marathi awareness messages go out.
6. **Outcome:** Outbreak contained in days instead of weeks.

## 11. Existing Systems and How We Differ

India already has **Bharat Pashudhan (NDLM)** for field workers, the **1962 Livestock Owner App** for farmers, and **NADRES** for disease reporting. We are an **early-warning layer that connects to them**, not a replacement.

| Gap in current tools | Our answer |
|---|---|
| Needs internet to record data | Offline-first app + IVR/SMS |
| Records data, limited early prediction | AI triage, cluster alerts, weather-based risk |
| Needs smartphone and registration | Toll-free call works on any phone |
| Generic messages | Multilingual alerts only to at-risk villages |

## 12. PPT Slide Plan (12 slides)

1. Title (project, team, problem ID)
2. Problem
3. Our idea + flow
4. Who uses what (IVR / app / dashboard)
5. Offline-first design
6. Online intelligence + weather risk map
7. Architecture and tech stack
8. Existing systems and our difference
9. Demo story
10. 3-month roadmap and team division
11. Impact
12. Future scope and conclusion: *"Detect early. Act fast. Save livestock and livelihoods."*

---

## 13. Future Scope (not built in the 3 months)

These features are part of the full vision and will be shown in the PPT as the next phase.

| Feature | What it adds |
|---|---|
| **Tele-consultation** | Chat / call / video with a vet using the already-synced case and history, reducing travel |
| **Photo-based disease detection** | Image model flags likely disease from photos of skin, mouth or hooves (e.g. Lumpy Skin Disease) |
| **Continuous learning** | Vet-verified diagnoses retrain the model; phones download the improved offline model on next sync |
| **WhatsApp channel** | Report and receive alerts through WhatsApp |
| **NDLM / Bharat Pashudhan integration** | Use the same 12-digit ear-tag ID so our data plugs into the national system |
| **Advanced weather and trend prediction** | More weather factors, market and animal movement, longer history for stronger forecasts |
| **More diseases, languages, platforms** | All major livestock diseases, more Indian languages (voice via Bhashini), iOS |
| **Real IVR at scale** | State-wide telephony integration instead of a demo number |
| **Security and analytics** | Full role-based access (farmer, para-vet, vet, lab, officer, admin), audit logs, usage analytics by region |

### Suggested long-term phases
- **Phase 2 (months 4–6):** pilot in 1–2 districts with real data, real IVR, NDLM ID linking.
- **Phase 3 (months 7–9):** photo detection, tele-consultation, continuous learning, WhatsApp.
- **Phase 4 (months 10–12):** state-wide rollout, more diseases and languages, full analytics.
