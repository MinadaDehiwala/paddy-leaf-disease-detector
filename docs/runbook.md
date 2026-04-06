# Runbook

## Local training (Mac)

```bash
cd ml
python3.13 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
./scripts/download_dataset.sh
./scripts/run_v2_profiles.sh
```

## Push model to app assets

```bash
cd ..
./mobile/scripts/sync_model_assets.sh v2-accurate
```

## Firebase bootstrap

```bash
cd firebase
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ./scripts/bootstrap_firebase.sh
cd ..
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ./firebase/scripts/configure_flutterfire.sh
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ./firebase/scripts/fetch_google_services.sh
```

## Anonymous auth enablement

```bash
python3 firebase/scripts/enable_anonymous_auth.py \
  --project-id <project-id>
```

Health check:

```bash
python3 firebase/scripts/check_project_health.py \
  --project-id <project-id> \
  --web-api-key <android-api-key>
```

## Publish model manifest + files

```bash
source ml/.venv/bin/activate
python ml/scripts/publish_model_to_firebase.py \
  --project-id <project-id> \
  --bucket <project-id>.firebasestorage.app \
  --artifact-dir ml/artifacts/v2-accurate
```

## Android build

```bash
cd mobile
flutter pub get
flutter test
flutter build apk --release
flutter build appbundle --release
```
