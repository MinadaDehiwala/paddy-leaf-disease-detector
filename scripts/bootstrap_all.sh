#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

PROJECT_ID="${PROJECT_ID:-paddy-leaf-ai-20260405}"
PACKAGE_NAME="${PACKAGE_NAME:-com.sliit.paddydisease}"

./scripts/upgrade_tools.sh

(
  cd firebase
  PROJECT_ID="$PROJECT_ID" PACKAGE_NAME="$PACKAGE_NAME" ./scripts/bootstrap_firebase.sh
)

PROJECT_ID="$PROJECT_ID" PACKAGE_NAME="$PACKAGE_NAME" ./firebase/scripts/configure_flutterfire.sh

echo "Bootstrap flow complete"
