# Architecture
```
 Farmer / vet / lab (Android app, offline or online)        Farmer (any phone)           Officials (browser)
          |                                              toll-free number: IVR / SMS      Website (Streamlit)
          +------------------------------+-------------------------+---------------------------+
                                         v
                           FastAPI backend  (backend/)
        report intake · triage (rules + ML) · sync · cluster detection · risk score · alerts · lab flow
                       |                      |                          |
              Supabase (PostgreSQL)    Weather API (OpenWeather)   SMS / voice provider (Twilio / Exotel)
```
App flow: Login, Role-based home, Report a case, AI triage on the phone, Save on the phone, Sync when online, Result and alerts back in the app.
Details: `API_CONTRACT.md`, `../database/schema.sql`, `PROJECT_PLAN.md`.
