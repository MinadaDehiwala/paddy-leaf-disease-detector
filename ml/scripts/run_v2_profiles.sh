#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

DATASET_DIR="${1:-data/raw/rice-leaf-disease-image}"
FAST_VERSION="${2:-v2-fast}"
ACCURATE_VERSION="${3:-v2-accurate}"

python scripts/train_and_export.py \
  --dataset-dir "$DATASET_DIR" \
  --artifacts-dir artifacts \
  --version "$FAST_VERSION" \
  --profile fast

python scripts/verify_artifacts.py --artifact-dir "artifacts/$FAST_VERSION"

python scripts/train_and_export.py \
  --dataset-dir "$DATASET_DIR" \
  --artifacts-dir artifacts \
  --version "$ACCURATE_VERSION" \
  --profile accurate

python scripts/verify_artifacts.py --artifact-dir "artifacts/$ACCURATE_VERSION"

python - <<'PY'
import json
from pathlib import Path

root = Path('artifacts')
for version in ['v2-fast', 'v2-accurate']:
    p = root / version / 'metrics.json'
    if not p.exists():
        continue
    m = json.loads(p.read_text())
    print(
        f"{version}: acc={m['test']['accuracy']:.4f}, "
        f"loss={m['test']['loss']:.4f}, "
        f"profile={m.get('profile')}, "
        f"backbone={m.get('backbone')}, "
        f"quant={m.get('actualQuantization')}"
    )
PY

echo "v2 training complete. Artifacts: artifacts/$FAST_VERSION and artifacts/$ACCURATE_VERSION"
