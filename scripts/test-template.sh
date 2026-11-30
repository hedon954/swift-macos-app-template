#!/usr/bin/env bash
# Exercise the files a new repository receives, with a different product identity.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
mkdir "$sandbox/project"
git archive HEAD | tar -x -C "$sandbox/project"
cd "$sandbox/project"
git init -q
cat >> Config/App.xcconfig <<'CONFIG'
APP_NAME = Template Smoke
APP_BUNDLE_ID = com.example.template-smoke
UPDATE_REPOSITORY = example/template-smoke
CONFIG
make setup
make release
export INSTALL_DIR="$sandbox/Applications"
make upgrade
make upgrade
app="$INSTALL_DIR/Template Smoke.app"
binary="$app/Contents/MacOS/Template Smoke"
[[ "$(lipo "$binary" -archs)" == arm64 ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" == com.example.template-smoke ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print :UpdateRepository' "$app/Contents/Info.plist")" == example/template-smoke ]]
codesign --verify --strict "$app"
universal=$(./scripts/xcodebuild.sh universal --app-path)
./scripts/verify-universal.sh "$universal"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
test -s "build/release/Template Smoke-$version.dmg"
