# Paddy Leaf Disease Detector v1.0.0

Initial QA release for Android.

## What is included

- Auth upgrade with:
  - Email/Password signup and login
  - Guest mode (`no cloud history`)
  - Logout support
- Detection flow:
  - Camera/gallery image selection
  - On-device model inference
  - Prediction confidence + top-k classes
- History:
  - Offline local history for all users
  - Firestore sync enabled only for signed-in email/password users
- Firebase integration:
  - Firestore user-scoped history (`users/{uid}/predictions`)
  - Rules/indexes for secure access

## QA credentials

- `qa.user1@example.com`
- `qa.user2@example.com`
- `qa.user3@example.com`

Password (all three):

- `ChangeMe123!`

## APK

- Asset: `app-release.apk`
- Build target: Android release
