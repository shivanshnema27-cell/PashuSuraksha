# Contributing

## Branches
| Branch | Purpose | Who can push |
|---|---|---|
| `main` | Stable, always demo-ready. Updated only from `develop` by Shivansh | pull request only |
| `develop` | Integration branch: everything that passed review | pull request only |
| `<name>/<topic>` | Your work, e.g. `shreyansh/sync-service`, `om/risk-map`, `shourya/ivr-prompts`, `shivansh/cluster-detection` | the owner |
Starter branches already exist: `shivansh/backend-setup`, `shreyansh/app-setup`, `om/website-setup`, `shourya/content-setup`.

## Daily flow (copy and paste)
```bash
git checkout develop && git pull                      # start from the latest develop
git checkout -b yourname/topic                        # new branch for one task (or: git checkout yourname/backend-setup)
# ... work, run tests ...
git add -A && git commit -m "app: add offline report form"
git pull --rebase origin develop                      # bring in others' changes, fix conflicts if any
git push -u origin yourname/topic
```
Then open a **pull request into `develop`** on GitHub. Fill in the template. Shivansh reviews within 24 hours. Merge only when the checks are green.

## Commit messages
`<area>: <what changed>` where area is one of `backend`, `app`, `website`, `db`, `data`, `docs`, `tests`, `ci`. Keep each commit small and focused.

## Pull request rules
- One topic per pull request, small enough to review in 15 minutes.
- Include tests, or say why not. Backend: `cd backend && pytest -q` must pass. Website: the page must start. App: `flutter analyze` and `flutter test`.
- Anything that touches `docs/API_CONTRACT.md` or `database/schema.sql` must say so in the title (`[CONTRACT]` or `[SCHEMA]`) and be announced to the whole team before merging.

## Contract and schema changes
1. Open an issue or message the group: what changes and why.
2. Shivansh edits `docs/API_CONTRACT.md` / `database/schema.sql` (and the copies in `docs/team/README_*.md` appendices).
3. Everyone pulls `develop`, then codes against the new version.

## Do not
- Commit `.env`, tokens, keys, `*.jks`, `secrets.toml`, or real phone numbers.
- Push directly to `main` or `develop`.
- Rename fields, codes or endpoints on your own.
- Start new features after the end of Week 9 (feature freeze).

## Merge to main
At the end of Weeks 4, 7, 9 and 11, Shivansh merges `develop` into `main` after the full-flow test by Shourya passes, and tags it (`v0.4`, `v0.7`, `v0.9`, `v1.0`).
