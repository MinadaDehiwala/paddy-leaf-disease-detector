#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SOURCE="${1:-v2-accurate}"

if [[ -d "$SOURCE" ]]; then
  ARTIFACT_DIR="$SOURCE"
elif [[ -d "$APP_ROOT/ml/artifacts/$SOURCE" ]]; then
  ARTIFACT_DIR="$APP_ROOT/ml/artifacts/$SOURCE"
else
  ARTIFACT_DIR="$APP_ROOT/ml/artifacts/v1"
fi

if [[ ! -f "$ARTIFACT_DIR/model.tflite" || ! -f "$ARTIFACT_DIR/labels.txt" ]]; then
  echo "ERROR: model.tflite or labels.txt not found in $ARTIFACT_DIR"
  exit 1
fi

cp "$ARTIFACT_DIR/model.tflite" "$APP_ROOT/mobile/assets/models/model.tflite"
cp "$ARTIFACT_DIR/labels.txt" "$APP_ROOT/mobile/assets/models/labels.txt"

echo "Synced model assets from: $ARTIFACT_DIR"
