#!/usr/bin/env bash
set -euo pipefail

PROJECT_ID="${PROJECT_ID:?Set PROJECT_ID}"
PACKAGE_NAME="${PACKAGE_NAME:-com.sliit.paddydisease}"
APP_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT_FILE="$APP_ROOT/mobile/android/app/google-services.json"

APP_ID=$(firebase apps:list ANDROID --project "$PROJECT_ID" --json 2>&1 | python3 -c 'import json,sys; pkg=sys.argv[1]; raw=sys.stdin.read(); idx=raw.find("{");
if idx==-1: raise SystemExit(1)
obj=json.loads(raw[idx:]); matches=[a for a in obj.get("result",[]) if a.get("packageName")==pkg]
if not matches: raise SystemExit(1)
print(matches[0]["appId"])' "$PACKAGE_NAME")

mkdir -p "$(dirname "$OUT_FILE")"
firebase apps:sdkconfig ANDROID "$APP_ID" --project "$PROJECT_ID" --out "$OUT_FILE" >/dev/null

echo "Saved: $OUT_FILE"
