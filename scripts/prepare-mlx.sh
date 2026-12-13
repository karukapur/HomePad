#!/bin/bash
# Export the optional variant to a disposable checkout. Never edit signing in place.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
mkdir -p .build
stage=$(mktemp -d "$PWD/.build/MLX.XXXXXXXX")
git archive HEAD HomePad HomePad.xcodeproj Package.swift Package.resolved scripts/MLX.resolved | tar -xf - -C "$stage"
cd "$stage"
mkdir LocalEngines
touch LocalEngines/MLX.enabled
cp scripts/MLX.resolved HomePad.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
sed -i '' 's/IPHONEOS_DEPLOYMENT_TARGET = 16.0;/IPHONEOS_DEPLOYMENT_TARGET = 17.0;/g' HomePad.xcodeproj/project.pbxproj
echo "$stage/HomePad.xcodeproj"
