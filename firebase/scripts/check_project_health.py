#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path
import urllib.request


def load_token() -> str:
    path = Path.home() / '.config' / 'configstore' / 'firebase-tools.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    token = data.get('tokens', {}).get('access_token', '')
    if not token:
        raise RuntimeError('Missing Firebase CLI access token. Run firebase login first.')
    return token


def http_get(url: str, token: str) -> tuple[int, str]:
    req = urllib.request.Request(url, headers={'Authorization': f'Bearer {token}'})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status, r.read().decode('utf-8')
    except Exception as exc:
        if hasattr(exc, 'read'):
            return getattr(exc, 'code', 0), exc.read().decode('utf-8')
        return 0, str(exc)


def main() -> None:
    parser = argparse.ArgumentParser(description='Check Firebase backend readiness for this app.')
    parser.add_argument('--project-id', required=True)
    parser.add_argument('--web-api-key', required=False, help='Optional API key to probe anonymous sign-in endpoint')
    args = parser.parse_args()

    token = load_token()

    checks = {
        'firestore_database': f'https://firestore.googleapis.com/v1/projects/{args.project_id}/databases/(default)',
        'model_manifest_doc': f'https://firestore.googleapis.com/v1/projects/{args.project_id}/databases/(default)/documents/config/model_current',
        'identity_config': f'https://identitytoolkit.googleapis.com/admin/v2/projects/{args.project_id}/config',
    }

    results = {}
    for key, url in checks.items():
        status, body = http_get(url, token)
        results[key] = {
            'status': status,
            'ok': 200 <= status < 300,
            'message': body[:250],
        }

    if args.web_api_key:
        url = f'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={args.web_api_key}'
        payload = json.dumps({'returnSecureToken': True}).encode('utf-8')
        req = urllib.request.Request(url, method='POST', data=payload, headers={'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                body = r.read().decode('utf-8')
                status = r.status
        except Exception as exc:
            status = getattr(exc, 'code', 0)
            body = exc.read().decode('utf-8') if hasattr(exc, 'read') else str(exc)

        results['anonymous_signin_probe'] = {
            'status': status,
            'ok': 200 <= status < 300,
            'message': body[:250],
        }

    print(json.dumps(results, indent=2))


if __name__ == '__main__':
    main()
