#!/usr/bin/env python3
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description="Verify exported TFLite artifact checksums.")
    parser.add_argument("--artifact-dir", type=Path, required=True)
    args = parser.parse_args()

    artifact_dir = args.artifact_dir
    checksums_path = artifact_dir / "checksums.json"
    model_path = artifact_dir / "model.tflite"
    labels_path = artifact_dir / "labels.txt"

    if not checksums_path.exists() or not model_path.exists() or not labels_path.exists():
        raise FileNotFoundError("Missing expected artifact files.")

    checksums = json.loads(checksums_path.read_text(encoding="utf-8"))
    model_ok = checksums["modelSha256"] == sha256_file(model_path)
    labels_ok = checksums["labelsSha256"] == sha256_file(labels_path)

    print(json.dumps({"modelChecksumOk": model_ok, "labelsChecksumOk": labels_ok}, indent=2))

    if not (model_ok and labels_ok):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
