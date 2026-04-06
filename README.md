# Paddy Leaf Disease Detector

Mobile AI app for paddy leaf disease classification using on-device inference, offline-first history, and Firebase-backed sync for authenticated users.

## Highlights

- Android-first Flutter app with camera/gallery detection flow
- On-device TensorFlow Lite inference (no server inference required)
- Offline-first behavior with local history cache
- Firebase Email/Password auth + guest mode
- Cloud history sync for signed-in users (`users/{uid}/predictions`)
- Runtime model update capability via Firebase Storage + checksum verification

## Version baseline (April 5, 2026)

- Flutter stable `3.41.6` (Dart `3.11.4` bundled)
- Firebase CLI `15.13.0`
- FlutterFire CLI `1.3.2`

## Tech stack

- Flutter (Android-first)
- TensorFlow Lite for on-device inference
- Firebase Auth (Email/Password + guest anonymous mode)
- Firestore for prediction history and model manifest
- Firebase Storage for model artifact delivery

## Architecture

- `mobile/lib/core`: app state and orchestration
- `mobile/lib/features`: UI screens (`auth`, `scan`, `history`)
- `mobile/lib/data`: repositories + services (auth, history, model update, inference)
- `ml`: training/export pipeline for TFLite artifacts
- `firebase`: rules, indexes, and admin scripts

## Folder layout

- `mobile/`: Flutter app
- `ml/`: local training + export pipeline
- `firebase/`: Firebase CLI config, rules, setup scripts
- `docs/`: setup and operations guides
- `scripts/`: machine/bootstrap scripts

## Quick start order

1. Upgrade tools:

```bash
./scripts/upgrade_tools.sh
```

2. Bootstrap Firebase:

```bash
cd firebase
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ./scripts/bootstrap_firebase.sh
cd ..
```

Note: if billing is not attached to the Firebase project, Storage bucket creation and API-based auth initialization can fail. The bootstrap script prints fallback guidance for those cases.

3. Configure FlutterFire:

```bash
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ./firebase/scripts/configure_flutterfire.sh
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ./firebase/scripts/fetch_google_services.sh
```

4. Seed demo users (optional for QA):

```bash
cp firebase/.env.demo-users.example firebase/.env.demo-users
# fill env values first
python3 firebase/scripts/seed_demo_users.py --env-file firebase/.env.demo-users --reset-passwords
```

5. Train model (v2 fast + accurate profiles):

```bash
cd ml
python3.13 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
./scripts/download_dataset.sh
./scripts/run_v2_profiles.sh
cd ..
```

6. Publish model:

```bash
source ml/.venv/bin/activate
python ml/scripts/publish_model_to_firebase.py \
  --project-id <project-id> \
  --bucket <bucket-name> \
  --artifact-dir ml/artifacts/v2-accurate
```

7. Build app:

```bash
cd mobile
flutter pub get
flutter test
flutter build apk --release
```

## Release

- Latest QA APK is published in GitHub Releases.
- Local build output path:
  - `mobile/build/app/outputs/flutter-apk/app-release.apk`

## Security notes

- Demo credentials are managed through env files and scripts; no hardcoded production credentials.
- `google-services.json` and local Firebase credential files are git-ignored.
