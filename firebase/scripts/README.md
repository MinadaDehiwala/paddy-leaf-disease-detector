# Firebase Scripts

## Demo user seeding (Email/Password auth)

This creates or updates 3 demo users in Firebase Auth without hardcoding credentials in source.

1. Create env file from template:

```bash
cp ../.env.demo-users.example ../.env.demo-users
```

2. Fill in values in `../.env.demo-users`:
- `FIREBASE_PROJECT_ID`
- `FIREBASE_SERVICE_ACCOUNT_PATH`
- `DEMO_USER_1_EMAIL` / `DEMO_USER_1_PASSWORD`
- `DEMO_USER_2_EMAIL` / `DEMO_USER_2_PASSWORD`
- `DEMO_USER_3_EMAIL` / `DEMO_USER_3_PASSWORD`

3. Run seed script:

```bash
python3 seed_demo_users.py --env-file ../.env.demo-users --reset-passwords
```

Notes:
- Idempotent: missing users are created, existing users are updated.
- Passwords are never printed.
- Install dependency if needed: `pip install firebase-admin`

## Auth provider setup

- Enable **Email/Password** in Firebase Console -> Authentication -> Sign-in method.
- Guest path uses **Anonymous** auth. If not enabled, run:

```bash
python3 enable_anonymous_auth.py --project-id <project-id>
```
