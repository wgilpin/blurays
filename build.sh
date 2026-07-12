#!/bin/bash
set -e

echo "Building APK..."
# Navigate to the Flutter project directory
cd mobile

# Build the release APK
flutter build apk

# Move the built APK to the root directory, overwriting any existing one
echo "Moving APK to root directory..."
mv build/app/outputs/flutter-apk/app-release.apk ../blurays_dedup.apk

echo "Done! The APK is available at the root of the repository as blurays_dedup.apk"
