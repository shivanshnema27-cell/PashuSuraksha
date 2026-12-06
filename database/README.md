# database/
`schema.sql` is the single source of truth for the Supabase / PostgreSQL schema (tables, indexes, triggers, cluster function, views, RLS, reference seed).
- Run it once in the Supabase SQL editor on a new project.
- Any change goes through a pull request that edits `schema.sql` **and** `../docs/API_CONTRACT.md`. After the first deployment add changes as numbered files in `migrations/` (for example `001_add_column.sql`) and tell the team.
