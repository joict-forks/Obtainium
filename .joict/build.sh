#!/usr/bin/env bash
# build.sh <upstream checkout> <dist dir>: Obtainium for the phone (arm64) as obtainium-joict-release.apk.
#
# BUILD_SECRETS_FILE (absent on pull requests) is JSON with the release signing key:
#   keystore_b64, keystore_password, key_alias, key_password
# Without it the build signs with a throwaway key: good enough to check that the
# patches compile, never published.
set -euo pipefail
src=$1 dist=$2
recipe=$(cd "$(dirname "$0")" && pwd)
cd "$src"

level=$(tr -d '[:space:]' < "$recipe/patch-level")
version=$(sed -n 's/^version: //p' pubspec.yaml)
[[ "$version" =~ ^[0-9.]+\+[0-9]+$ ]] || { echo "::error::unexpected version in pubspec.yaml: $version"; exit 1; }
name="${version%+*}-joict$level"
# The patch level goes after upstream's build number (2364 -> 236401), so every release is newer to Android.
number=$(( ${version#*+} * 100 + level ))

# Upstream's Gradle script picks up android/key.properties.
keys=$(mktemp -d)
trap 'rm -rf "$keys" "$src/android/key.properties"' EXIT
if [ -n "${BUILD_SECRETS_FILE:-}" ]; then
  secret() { jq -er --arg k "$1" '.[$k]' "$BUILD_SECRETS_FILE"; }
  secret keystore_b64 | base64 --decode > "$keys/release.jks"
  store_password=$(secret keystore_password) alias=$(secret key_alias) key_password=$(secret key_password)
  publish=true
else
  store_password=check1 alias=check key_password=check1
  keytool -genkeypair -keystore "$keys/release.jks" -storepass check1 -keypass check1 -alias check \
    -keyalg RSA -keysize 2048 -validity 1 -dname CN=check >/dev/null
  publish=false
fi
(umask 077; printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=%s\nkeyPassword=%s\n' \
  "$keys/release.jks" "$store_password" "$alias" "$key_password" > android/key.properties)

"$recipe/flutter.sh" pub get --enforce-lockfile
"$recipe/flutter.sh" build apk --release --flavor normal --target-platform android-arm64 --split-per-abi \
  --build-name "$name" --build-number "$number" --dart-define="APP_VERSION=$name"

apk=build/app/outputs/flutter-apk/app-arm64-v8a-normal-release.apk
test -s "$apk"
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
"$tools/apksigner" verify --print-certs "$apk" | grep 'SHA-256'
"$tools/aapt2" dump badging "$apk" | grep -E '^package:|^application-label:'
if [ "$publish" = true ]; then cp "$apk" "$dist/obtainium-joict-release.apk"; fi
