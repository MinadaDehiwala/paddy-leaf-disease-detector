#!/usr/bin/env python3
from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path
from typing import Dict

try:
    import firebase_admin
    from firebase_admin import auth, credentials
except Exception as exc:  # pragma: no cover - CLI surface
    raise SystemExit(
        "Missing dependency 'firebase-admin'. Install it with: pip install firebase-admin"
    ) from exc


@dataclass(frozen=True)
class DemoUser:
    email: str
    password: str


def _parse_env_file(path: Path) -> Dict[str, str]:
    if not path.exists():
        raise FileNotFoundError(f"Env file not found: {path}")
    data: Dict[str, str] = {}
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        data[key.strip()] = value.strip().strip('"').strip("'")
    return data


def _require(env: Dict[str, str], key: str) -> str:
    value = env.get(key, "").strip()
    if not value:
        raise ValueError(f"Missing required env value: {key}")
    return value


def _load_users(env: Dict[str, str]) -> list[DemoUser]:
    users: list[DemoUser] = []
    for idx in (1, 2, 3):
        email = _require(env, f"DEMO_USER_{idx}_EMAIL")
        password = _require(env, f"DEMO_USER_{idx}_PASSWORD")
        users.append(DemoUser(email=email, password=password))
    return users


def _init_admin(project_id: str, service_account_path: Path) -> None:
    cred = credentials.Certificate(str(service_account_path))
    firebase_admin.initialize_app(cred, {"projectId": project_id})


def _mask_email(email: str) -> str:
    local, _, domain = email.partition("@")
    if not domain:
        return "***"
    if len(local) <= 2:
        masked_local = local[0] + "*" * (len(local) - 1)
    else:
        masked_local = local[:2] + "*" * (len(local) - 2)
    return f"{masked_local}@{domain}"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Seed or update three Firebase Auth demo users from env values."
    )
    parser.add_argument(
        "--env-file",
        default=str(Path(__file__).resolve().parents[1] / ".env.demo-users"),
        help="Path to .env file containing demo-user credentials.",
    )
    parser.add_argument(
        "--reset-passwords",
        action="store_true",
        help="Reset password for existing users to the env password.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate input and print intended operations without writing.",
    )
    args = parser.parse_args()

    env = _parse_env_file(Path(args.env_file).expanduser())
    project_id = _require(env, "FIREBASE_PROJECT_ID")
    service_account_path = Path(_require(env, "FIREBASE_SERVICE_ACCOUNT_PATH")).expanduser()
    users = _load_users(env)

    if not service_account_path.exists():
        raise FileNotFoundError(f"Service account file not found: {service_account_path}")

    if args.dry_run:
        print("Dry run only. Parsed demo users:")
        for user in users:
            print(f"  - {_mask_email(user.email)}")
        return

    _init_admin(project_id=project_id, service_account_path=service_account_path)

    summary: list[str] = []
    for user in users:
        try:
            existing = auth.get_user_by_email(user.email)
            if args.reset_passwords:
                updated = auth.update_user(
                    existing.uid,
                    password=user.password,
                    disabled=False,
                )
                summary.append(
                    f"updated {_mask_email(user.email)} (uid={updated.uid[:8]}...)"
                )
            else:
                auth.update_user(existing.uid, disabled=False)
                summary.append(
                    f"kept {_mask_email(user.email)} (uid={existing.uid[:8]}...)"
                )
        except auth.UserNotFoundError:
            created = auth.create_user(
                email=user.email,
                password=user.password,
                email_verified=True,
                disabled=False,
            )
            summary.append(
                f"created {_mask_email(user.email)} (uid={created.uid[:8]}...)"
            )

    print("Demo user seeding complete:")
    for line in summary:
        print(f"  - {line}")
    print("Passwords were read from env and were not printed.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:  # pragma: no cover - CLI error surface
        print(str(exc))
        raise SystemExit(1)
