# Firebase Setup (CLI-first)

## 1. Bootstrap Firebase project and rules

```bash
cd firebase
PROJECT_ID=paddy-leaf-ai-2026 PACKAGE_NAME=com.sliit.paddydisease ./scripts/bootstrap_firebase.sh
```

## 2. Configure Flutter app with FlutterFire

```bash
cd ..
PROJECT_ID=paddy-leaf-ai-2026 PACKAGE_NAME=com.sliit.paddydisease ./firebase/scripts/configure_flutterfire.sh
PROJECT_ID=paddy-leaf-ai-2026 PACKAGE_NAME=com.sliit.paddydisease ./firebase/scripts/fetch_google_services.sh
```

## 3. Enable anonymous auth (API script)

```bash
python3 firebase/scripts/enable_anonymous_auth.py \
  --project-id paddy-leaf-ai-2026
```

If this returns `CONFIGURATION_NOT_FOUND`, open Firebase Console -> Authentication -> Get started once, then rerun the command.
If it returns `BILLING_NOT_ENABLED`, this project is on Spark/no billing; enable Anonymous provider once in Firebase Console manually.

## 4. Publish trained model artifacts

```bash
python3 ml/scripts/publish_model_to_firebase.py \
  --project-id paddy-leaf-ai-2026 \
  --bucket paddy-leaf-ai-2026.firebasestorage.app \
  --artifact-dir ml/artifacts/v1
```

If Storage deploy/upload fails with billing errors, attach billing to the Firebase project first, then initialize Storage in Firebase Console.

## 5. Optional seed manifest example

Firestore document path: `config/model_current`

```json
{
  "version": "v1",
  "modelPath": "models/v1/model.tflite",
  "labelsPath": "models/v1/labels.txt",
  "modelSha256": "...",
  "labelsSha256": "...",
  "inputSize": 224,
  "updatedAt": "server timestamp"
}
```
