#!/usr/bin/env python3
from __future__ import annotations

import argparse
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path
import urllib.request


def hash_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as f:
      for chunk in iter(lambda: f.read(1024 * 1024), b''):
        digest.update(chunk)
    return digest.hexdigest()


def load_access_token(token_arg: str | None) -> str:
    if token_arg:
        return token_arg
    token_cache = Path.home() / '.config' / 'configstore' / 'firebase-tools.json'
    data = json.loads(token_cache.read_text(encoding='utf-8'))
    token = data.get('tokens', {}).get('access_token', '')
    if not token:
        raise RuntimeError('Unable to read access token from firebase-tools cache.')
    return token


def main() -> None:
    parser = argparse.ArgumentParser(description='Seed config/model_current in Firestore using REST API.')
    parser.add_argument('--project-id', required=True)
    parser.add_argument('--version', required=True)
    parser.add_argument('--model-path', required=True)
    parser.add_argument('--labels-path', required=True)
    parser.add_argument('--model-file', type=Path, required=True)
    parser.add_argument('--labels-file', type=Path, required=True)
    parser.add_argument('--input-size', type=int, default=224)
    parser.add_argument('--access-token')
    args = parser.parse_args()

    token = load_access_token(args.access_token)

    payload = {
        'fields': {
            'version': {'stringValue': args.version},
            'modelPath': {'stringValue': args.model_path},
            'labelsPath': {'stringValue': args.labels_path},
            'modelSha256': {'stringValue': hash_file(args.model_file)},
            'labelsSha256': {'stringValue': hash_file(args.labels_file)},
            'inputSize': {'integerValue': str(args.input_size)},
            'updatedAt': {'timestampValue': datetime.now(timezone.utc).isoformat().replace('+00:00', 'Z')},
        }
    }

    doc_url = (
        f"https://firestore.googleapis.com/v1/projects/{args.project_id}/databases/(default)/"
        'documents/config/model_current?updateMask.fieldPaths=version&'
        'updateMask.fieldPaths=modelPath&updateMask.fieldPaths=labelsPath&'
        'updateMask.fieldPaths=modelSha256&updateMask.fieldPaths=labelsSha256&'
        'updateMask.fieldPaths=inputSize&updateMask.fieldPaths=updatedAt'
    )

    req = urllib.request.Request(
        doc_url,
        method='PATCH',
        data=json.dumps(payload).encode('utf-8'),
        headers={
            'Authorization': f'Bearer {token}',
            'Content-Type': 'application/json',
        },
    )

    with urllib.request.urlopen(req, timeout=60) as response:
        print(response.status)
        print(response.read().decode('utf-8'))


if __name__ == '__main__':
    main()
