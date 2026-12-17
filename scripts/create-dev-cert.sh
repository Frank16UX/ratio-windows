#!/usr/bin/env bash
# Creates a self-signed code-signing identity ("Ratio Windows Development") in
# the login keychain. Run once per machine.
#
# Why: macOS ties the Accessibility permission to the app's code signature.
# Ad-hoc signatures change with every build, so macOS would forget the
# permission after each rebuild or update. A stable identity keeps it.
#
# Not needed if you have an Apple Development / Developer ID certificate.
# Pass it instead: RW_SIGN_IDENTITY="Apple Development: …" make app
set -euo pipefail

NAME="Ratio Windows Development"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
# System LibreSSL, not a Homebrew OpenSSL 3 on PATH: OpenSSL 3 writes .p12 files
# with AES/PBKDF2, which `security import` rejects ("MAC verification failed").
OPENSSL=/usr/bin/openssl

if security find-identity -p codesigning 2>/dev/null | grep -q "\"$NAME\""; then
  echo "✓ \"$NAME\" already exists."
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/cert.cnf" <<CNF
[ req ]
distinguished_name = dn
x509_extensions    = ext
prompt             = no
[ dn ]
CN = $NAME
[ ext ]
basicConstraints = critical, CA:false
keyUsage         = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF

"$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/cert.cnf" 2>/dev/null

# Throwaway transport password; the identity lives in your login keychain.
"$OPENSSL" pkcs12 -export -name "$NAME" \
  -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
  -out "$TMP/identity.p12" -passout pass:ratiowindows 2>/dev/null

# -T pre-authorises codesign so it can use the key without a prompt.
security import "$TMP/identity.p12" -k "$KEYCHAIN" -P ratiowindows -T /usr/bin/codesign

echo "✓ Created \"$NAME\". Rebuild with: make app"
echo "  (Keychain Access shows it as untrusted. That's expected and fine for local signing.)"
