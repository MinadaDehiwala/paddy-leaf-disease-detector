#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MOBILE_DIR="$APP_ROOT/mobile"
PROJECT_ID="${PROJECT_ID:-paddy-leaf-ai-20260405}"
PACKAGE_NAME="${PACKAGE_NAME:-com.sliit.paddydisease}"

cd "$MOBILE_DIR"

CI=true flutterfire configure \
  --project "$PROJECT_ID" \
  --platforms android \
  --android-package-name "$PACKAGE_NAME" \
  --out lib/firebase_options.dart \
  --yes

echo "FlutterFire configured for project: $PROJECT_ID"
