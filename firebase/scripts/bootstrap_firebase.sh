#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

PROJECT_ID="${PROJECT_ID:-paddy-leaf-ai-20260405}"
DISPLAY_NAME="${DISPLAY_NAME:-Paddy Leaf AI}"
PACKAGE_NAME="${PACKAGE_NAME:-com.sliit.paddydisease}"
FIRESTORE_LOCATION="${FIRESTORE_LOCATION:-asia-southeast1}"

if ! command -v firebase >/dev/null 2>&1; then
  echo "firebase CLI is required"
  exit 1
fi

json_output() {
  "$@" 2>&1 | python3 -c 'import json,sys; raw=sys.stdin.read(); i=raw.find("{");
if i==-1: raise SystemExit(1)
print(json.dumps(json.loads(raw[i:])))'
}

project_exists() {
  json_output firebase projects:list --json | python3 -c 'import json,sys; pid=sys.argv[1]; data=json.load(sys.stdin);
raise SystemExit(0 if any(p.get("projectId")==pid for p in data.get("result",[])) else 1)' "$PROJECT_ID"
}

android_app_exists() {
  json_output firebase apps:list ANDROID --project "$PROJECT_ID" --json | python3 -c 'import json,sys; pkg=sys.argv[1]; data=json.load(sys.stdin);
raise SystemExit(0 if any(a.get("packageName")==pkg for a in data.get("result",[])) else 1)' "$PACKAGE_NAME"
}

default_firestore_exists() {
  json_output firebase firestore:databases:list --project "$PROJECT_ID" --json | python3 -c 'import json,sys; data=json.load(sys.stdin);
raise SystemExit(0 if any(d.get("name","").endswith("/databases/(default)") for d in data.get("result",[])) else 1)'
}

echo "Checking Firebase project..."
if project_exists; then
  echo "Project exists: $PROJECT_ID"
else
  echo "Creating project: $PROJECT_ID"
  firebase projects:create "$PROJECT_ID" --display-name "$DISPLAY_NAME" --non-interactive
fi

firebase use "$PROJECT_ID" --add --non-interactive || firebase use "$PROJECT_ID" --non-interactive

echo "Registering Android app..."
if ! android_app_exists; then
  firebase apps:create ANDROID "Paddy Disease Android" \
    --package-name "$PACKAGE_NAME" \
    --project "$PROJECT_ID" \
    --non-interactive || true

  sleep 10
  if ! android_app_exists; then
    echo "ERROR: Android app creation did not complete."
    exit 1
  fi
else
  echo "Android app already exists for package: $PACKAGE_NAME"
fi

echo "Ensuring Firestore database..."
if ! default_firestore_exists; then
  firebase firestore:databases:create "(default)" \
    --location "$FIRESTORE_LOCATION" \
    --project "$PROJECT_ID" \
    --delete-protection ENABLED \
    --point-in-time-recovery DISABLED \
    --non-interactive || true

  sleep 10
  if ! default_firestore_exists; then
    echo "ERROR: Firestore database creation failed."
    exit 1
  fi
else
  echo "Default Firestore database already exists"
fi

echo "Deploying Firestore rules/indexes..."
firebase deploy --only firestore --project "$PROJECT_ID" --non-interactive

echo "Deploying Storage rules (best effort)..."
if ! firebase deploy --only storage --project "$PROJECT_ID" --non-interactive; then
  echo "WARNING: Storage deploy failed. Usually means Firebase Storage bucket is not initialized yet."
fi

echo "Enabling anonymous auth (best effort)..."
if ! python3 scripts/enable_anonymous_auth.py --project-id "$PROJECT_ID"; then
  echo "WARNING: Could not enable anonymous auth via API. Open Firebase Console -> Authentication and enable Anonymous provider once."
fi

echo "Bootstrap complete."
