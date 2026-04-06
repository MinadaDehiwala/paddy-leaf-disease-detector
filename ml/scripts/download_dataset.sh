#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
RAW_DIR="$ROOT_DIR/data/raw"
ZIP_PATH="$RAW_DIR/rice-leaf-disease-image.zip"
EXTRACT_DIR="$RAW_DIR/rice-leaf-disease-image"
KAGGLE_SLUG="nirmalsankalana/rice-leaf-disease-image"

mkdir -p "$RAW_DIR"

SKIP_DOWNLOAD="false"
if [[ "${1:-}" == "--skip-download" ]]; then
  SKIP_DOWNLOAD="true"
fi

if [[ "$SKIP_DOWNLOAD" == "false" ]]; then
  echo "Downloading dataset..."
  if command -v kaggle >/dev/null 2>&1; then
    kaggle datasets download -d "$KAGGLE_SLUG" -p "$RAW_DIR" -f "rice-leaf-disease-image.zip"
  else
    if [[ -n "${KAGGLE_USERNAME:-}" && -n "${KAGGLE_KEY:-}" ]]; then
      curl -L -u "${KAGGLE_USERNAME}:${KAGGLE_KEY}" \
        -o "$ZIP_PATH" \
        "https://www.kaggle.com/api/v1/datasets/download/${KAGGLE_SLUG}"
    else
      # Best-effort fallback for environments where Kaggle API auth is already available
      # through session/cookie configuration.
      curl -L \
        -o "$ZIP_PATH" \
        "https://www.kaggle.com/api/v1/datasets/download/${KAGGLE_SLUG}"
    fi
  fi
fi

if [[ ! -f "$ZIP_PATH" ]]; then
  echo "ERROR: dataset zip not found at $ZIP_PATH"
  exit 1
fi

if ! unzip -tq "$ZIP_PATH" >/dev/null 2>&1; then
  echo "ERROR: Downloaded file is not a valid zip archive."
  echo "If this is a Kaggle auth issue, set KAGGLE_USERNAME/KAGGLE_KEY or install kaggle CLI with ~/.kaggle/kaggle.json."
  exit 1
fi

echo "Extracting dataset..."
rm -rf "$EXTRACT_DIR"
unzip -q "$ZIP_PATH" -d "$EXTRACT_DIR"

echo "Dataset ready at: $EXTRACT_DIR"
