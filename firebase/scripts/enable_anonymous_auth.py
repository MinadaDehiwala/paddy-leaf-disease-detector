#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path
import urllib.parse
import urllib.request
from urllib.error import HTTPError


def request_json(
    *,
    url: str,
    token: str,
    method: str,
    payload: dict | None = None,
) -> dict:
    req = urllib.request.Request(
        url,
        method=method,
        data=None if payload is None else json.dumps(payload).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        raw = resp.read().decode("utf-8")
    return json.loads(raw) if raw.strip() else {}


def try_initialize_identity_platform(project_id: str, token: str) -> tuple[bool, str]:
    url = f"https://identitytoolkit.googleapis.com/v2/projects/{project_id}/identityPlatform:initializeAuth"
    try:
        request_json(url=url, token=token, method="POST", payload={})
        return True, "Identity Platform initialized."
    except HTTPError as exc:
        body = exc.read().decode("utf-8")
        if "BILLING_NOT_ENABLED" in body:
            return (
                False,
                "Identity Platform initialization failed: BILLING_NOT_ENABLED. "
                "For Spark/no-billing projects, enable Anonymous auth once in Firebase Console -> Authentication.",
            )
        return False, f"Identity Platform initialization failed: {body}"
    except Exception as exc:  # pragma: no cover - defensive path
        return False, f"Identity Platform initialization failed: {exc}"


def main() -> None:
    parser = argparse.ArgumentParser(description="Enable Firebase anonymous auth via Identity Toolkit Admin API.")
    parser.add_argument("--project-id", required=True)
    parser.add_argument("--access-token", help="OAuth access token. If omitted, reads firebase-tools token cache.")
    args = parser.parse_args()

    if args.access_token:
        token = args.access_token
    else:
        token_cache = Path.home() / ".config" / "configstore" / "firebase-tools.json"
        if not token_cache.exists():
            raise FileNotFoundError("firebase-tools token cache not found and no access token was provided.")
        payload = json.loads(token_cache.read_text(encoding="utf-8"))
        token = payload.get("tokens", {}).get("access_token", "")
        if not token:
            raise RuntimeError("Unable to read access token from firebase-tools cache.")

    base_url = f"https://identitytoolkit.googleapis.com/admin/v2/projects/{args.project_id}/config"
    query = urllib.parse.urlencode({"updateMask": "signIn.anonymous.enabled"})
    url = f"{base_url}?{query}"
    payload = {"signIn": {"anonymous": {"enabled": True}}}

    try:
        body = request_json(url=url, token=token, method="PATCH", payload=payload)
    except HTTPError as exc:
        details = exc.read().decode("utf-8")
        if "CONFIGURATION_NOT_FOUND" in details:
            initialized, message = try_initialize_identity_platform(args.project_id, token)
            if not initialized:
                raise RuntimeError(
                    "Failed to enable anonymous auth because the Identity Toolkit config is missing. "
                    f"{message}"
                ) from exc

            body = request_json(url=url, token=token, method="PATCH", payload=payload)
        else:
            raise RuntimeError(f"Failed to enable anonymous auth: {details}") from exc
    except Exception as exc:
        raise RuntimeError(f"Failed to enable anonymous auth: {exc}") from exc

    print(json.dumps(body, indent=2))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:  # pragma: no cover - CLI error surface
        print(str(exc))
        raise SystemExit(1)
