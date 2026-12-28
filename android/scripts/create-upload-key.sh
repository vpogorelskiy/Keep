#!/bin/bash
# Creates the Play upload key once per app: the keystore in ~/.config/keep/android/, its random password in the login
# Keychain. Never replaces an existing key. Usage: android/scripts/create-upload-key.sh   (ADR 0084)
set -euo pipefail
umask 077

dir="${KEEP_ANDROID_SECRETS:-$HOME/.config/keep/android}"
keystore="$dir/upload-key.p12"
service="keep-android-upload-key"
alias="upload"

if [[ -e "$keystore" ]]; then
    echo "error: $keystore exists already; Play accepts only the key it knows, so it isn't replaced" >&2
    exit 1
fi
if security find-generic-password -s "$service" >/dev/null 2>&1; then
    echo "error: the Keychain has '$service' but $keystore is missing: restore the keystore from its backup" >&2
    exit 1
fi

mkdir -p "$dir"
temp="$(mktemp -d "$dir/.new-key.XXXXXX")"
trap 'rm -rf "$temp"' EXIT

# Passed through the environment and standard input, so it never shows in the process list.
KEEP_NEW_KEY_PASSWORD="$(openssl rand -hex 24)"
export KEEP_NEW_KEY_PASSWORD
keytool -genkeypair -storetype PKCS12 -keystore "$temp/upload-key.p12" -alias "$alias" \
    -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=Keep Android upload key" \
    -storepass:env KEEP_NEW_KEY_PASSWORD
security -i <<< "add-generic-password -s $service -a $alias -l \"Keep Android upload key\" -w $KEEP_NEW_KEY_PASSWORD"

# `security -i` succeeds even when its command fails, so read the password back before keeping the key.
if [[ "$(security find-generic-password -s "$service" -w)" != "$KEEP_NEW_KEY_PASSWORD" ]]; then
    echo "error: the Keychain didn't store the password; no key was created" >&2
    exit 1
fi
mv -n "$temp/upload-key.p12" "$keystore"

echo "Created $keystore; its password is the Keychain item '$service'. Back up both."
keytool -list -v -keystore "$keystore" -storepass:env KEEP_NEW_KEY_PASSWORD | grep 'SHA256:'
