#!/bin/bash

# Exit on error
set -e

echo "=== System Information ==="
echo "Node version: $(node -v)"
echo "Git version: $(git --version)"

echo "=== Installing Flutter SDK ==="
# Clone the stable channel of Flutter
git clone https://github.com/flutter/flutter.git -b stable --depth 1

# Export path
export PATH="$PATH:$(pwd)/flutter/bin"

# Pre-download development binaries
echo "=== Running Flutter Doctor ==="
flutter doctor -v

# Enable Web support
flutter config --enable-web

echo "=== Getting Pub Packages ==="
flutter pub get

echo "=== Building Flutter Web App (Release) ==="
flutter build web --release --web-renderer canvaskit

echo "=== Build Completed Successfully ==="
