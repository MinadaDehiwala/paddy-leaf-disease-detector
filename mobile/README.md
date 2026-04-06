# Flutter App (Android-first)

## Core features

- Capture/import paddy leaf image
- On-device TFLite disease classification
- Firebase auth (Email/Password login + Guest mode)
- Firestore prediction history
- Runtime model updates from Firebase Storage with SHA-256 verification

## First-time setup

```bash
flutter create --platforms=android .
flutter pub get
```

## Firebase config

```bash
PROJECT_ID=<project-id> PACKAGE_NAME=com.sliit.paddydisease ../firebase/scripts/configure_flutterfire.sh
```

## Model assets

```bash
./scripts/sync_model_assets.sh ../ml/artifacts/v1
```

## Run and build

```bash
flutter run
flutter test
flutter build apk --release
flutter build appbundle --release
```
