#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from datetime import datetime, timezone
from pathlib import Path

from google.cloud import firestore, storage


def main() -> None:
    parser = argparse.ArgumentParser(description="Upload model artifacts to Firebase Storage and update Firestore manifest.")
    parser.add_argument("--project-id", required=True)
    parser.add_argument("--bucket", required=True, help="Firebase storage bucket e.g. your-project.appspot.com")
    parser.add_argument("--artifact-dir", type=Path, required=True)
    parser.add_argument("--version", default="", help="Optional explicit version override")
    args = parser.parse_args()

    artifact_dir = args.artifact_dir
    checksums = json.loads((artifact_dir / "checksums.json").read_text(encoding="utf-8"))
    metrics = json.loads((artifact_dir / "metrics.json").read_text(encoding="utf-8"))

    version = args.version or checksums.get("version") or metrics.get("version")
    if not version:
        raise ValueError("Version not found in artifacts. Provide --version.")

    model_local = artifact_dir / "model.tflite"
    labels_local = artifact_dir / "labels.txt"

    model_storage_path = f"models/{version}/model.tflite"
    labels_storage_path = f"models/{version}/labels.txt"

    storage_client = storage.Client(project=args.project_id)
    bucket = storage_client.bucket(args.bucket)

    model_blob = bucket.blob(model_storage_path)
    model_blob.upload_from_filename(model_local)

    labels_blob = bucket.blob(labels_storage_path)
    labels_blob.upload_from_filename(labels_local)

    db = firestore.Client(project=args.project_id)
    db.collection("config").document("model_current").set(
        {
            "version": version,
            "modelPath": model_storage_path,
            "labelsPath": labels_storage_path,
            "modelSha256": checksums["modelSha256"],
            "labelsSha256": checksums["labelsSha256"],
            "inputSize": metrics.get("imageSize", 224),
            "updatedAt": datetime.now(timezone.utc),
            "source": "ml/scripts/publish_model_to_firebase.py",
        },
        merge=True,
    )

    print(
        json.dumps(
            {
                "projectId": args.project_id,
                "bucket": args.bucket,
                "version": version,
                "modelPath": model_storage_path,
                "labelsPath": labels_storage_path,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
