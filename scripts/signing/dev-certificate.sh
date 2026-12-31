#!/usr/bin/env bash
# Makes the Apple Development certificate that the TestFlight build reuses. Without it, every run on a
# fresh GitHub Mac creates another certificate until Apple's limit is reached. Run in WSL, once a year.
#
#   dev-certificate.sh request            writes a private key and a request to upload to Apple
#   dev-certificate.sh package FILE.cer   turns Apple's certificate into the two GitHub secrets
set -euo pipefail

dir="${SIGNING_DIR:-$HOME/overlo4d-signing}"  # outside the repository: the key must never be committed
umask 077

case "${1:-}" in
  request)
    mkdir -p "$dir"
    if [ -e "$dir/development.key" ]; then
      echo "$dir/development.key already exists. Move it away to start over." >&2
      exit 1
    fi
    openssl req -new -newkey rsa:2048 -nodes -subj "/CN=Overlo4d CI" \
      -keyout "$dir/development.key" -out "$dir/development.csr"
    echo "Upload $dir/development.csr at https://developer.apple.com/account/resources/certificates/add"
    echo "(choose Apple Development), download the certificate, then run: $0 package FILE.cer"
    ;;
  package)
    certificate="${2:?Give the .cer file you downloaded from Apple}"
    openssl x509 -inform der -in "$certificate" -out "$dir/development.pem"
    openssl rand -hex 24 > "$dir/password.txt"
    # -legacy: macOS cannot read the encryption OpenSSL 3 uses by default.
    openssl pkcs12 -export -legacy -inkey "$dir/development.key" -in "$dir/development.pem" \
      -out "$dir/development.p12" -passout "file:$dir/password.txt"
    base64 < "$dir/development.p12" | tr -d '\n' > "$dir/development.p12.base64"
    echo "Add two secrets at https://github.com/Sadraiii/Overlo4d/settings/secrets/actions"
    echo "  DEV_CERT_P12_BASE64  the contents of $dir/development.p12.base64"
    echo "  DEV_CERT_PASSWORD    the contents of $dir/password.txt"
    ;;
  *)
    echo "Usage: $0 request | package FILE.cer" >&2
    exit 2
    ;;
esac
