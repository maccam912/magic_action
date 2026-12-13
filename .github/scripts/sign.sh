#!/usr/bin/env bash
set -euo pipefail
: "${ANDROID_KEYSTORE_BASE64:?Missing ANDROID_KEYSTORE_BASE64}"
: "${ANDROID_KEY_PASSWORD:?Missing ANDROID_KEY_PASSWORD}"
: "${ANDROID_KEY_ALIAS:?Missing ANDROID_KEY_ALIAS}"
umask 077
keystore=$(mktemp "${RUNNER_TEMP}/vesperwake.XXXXXXXX")
trap 'rm -f "$keystore"' EXIT
printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > "$keystore"
unset ANDROID_KEYSTORE_BASE64
signer="$ANDROID_HOME/build-tools/36.1.0/apksigner"
for directory in build/releases/*; do
    (
        cd "$directory"
        apks=(Where-Winter-Goes-Android.apk Vesperwake-Android.apk)
        for apk in "${apks[@]}"; do
            "$signer" sign --v4-signing-enabled false --ks "$keystore" \
                --ks-key-alias "$ANDROID_KEY_ALIAS" --ks-pass env:ANDROID_KEY_PASSWORD \
                --key-pass env:ANDROID_KEY_PASSWORD "$apk"
            "$signer" verify --verbose "$apk"
        done
        sha256sum "${apks[@]}" Where-Winter-Goes.html Vesperwake-Linux-x64.tar.gz Vesperwake-Windows-x64.zip Vesperwake-macOS.zip > checksums.tmp
        mv checksums.tmp SHA256SUMS.txt
    )
done
