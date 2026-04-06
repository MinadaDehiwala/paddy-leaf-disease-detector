#!/usr/bin/env bash
set -euo pipefail

# Flutter + Dart
flutter upgrade --force

# Firebase CLI
npm install -g firebase-tools@15.13.0

# FlutterFire CLI
dart pub global activate flutterfire_cli 1.3.2

flutter --version
dart --version
firebase --version
CI=true flutterfire --version
