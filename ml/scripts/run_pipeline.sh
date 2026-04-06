#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-v1}"
PROFILE="${2:-baseline}"

python scripts/train_and_export.py \
  --dataset-dir data/raw/rice-leaf-disease-image \
  --artifacts-dir artifacts \
  --version "$VERSION" \
  --profile "$PROFILE"

python scripts/verify_artifacts.py --artifact-dir "artifacts/$VERSION"

echo "Pipeline complete for version: $VERSION (profile: $PROFILE)"
