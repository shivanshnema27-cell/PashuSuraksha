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
