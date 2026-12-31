#!/usr/bin/env bash
# CI only (macOS): puts the saved development certificate into a throwaway keychain, so Xcode signs
# with it instead of creating a new one. Reads DEV_CERT_P12_BASE64 and DEV_CERT_PASSWORD.
set -euo pipefail

keychain="$RUNNER_TEMP/signing.keychain-db"
keychain_password=$(openssl rand -hex 24)
p12="$RUNNER_TEMP/development.p12"
trap 'rm -f "$p12"' EXIT

printf '%s' "$DEV_CERT_P12_BASE64" | base64 --decode > "$p12"
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"  # stay unlocked for the whole job
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$p12" -k "$keychain" -P "$DEV_CERT_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
# Lets codesign use the key without a password prompt, which would hang the job.
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" > /dev/null
security list-keychains -d user -s "$keychain" login.keychain-db
