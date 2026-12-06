# app/  (owner: Shreyansh)
Flutter Android app that works offline and online. Full spec: `../docs/team/README_Shreyansh.md`.

The Flutter SDK is not part of this repo. Create the Flutter project once, in this folder:
```bash
cd app
flutter create --platforms=android --org in.pashusuraksha --project-name pashusuraksha .
```
`flutter create .` keeps the existing `assets/` and `README.md`. Then add the packages in the spec (M1) to `pubspec.yaml`, register `assets/triage_rules.json` under `flutter: assets:`, and create the folders listed in M2.

`assets/triage_rules.json` is a starter generated from `backend/data/triage_rules.csv`. Shivansh's `scripts/export_phone_assets.py` regenerates it; never edit it by hand.
