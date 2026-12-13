#!/usr/bin/env bash
# Build an unsigned APK. Release signing happens in the same step as Vesperwake.
set -euo pipefail
: "${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK directory}"
if [[ $# -ne 3 ]]; then
    echo "Usage: bash tools/winter-android/build.sh VERSION_CODE VERSION_NAME OUTPUT.apk" >&2
    exit 1
fi

source_dir=$(cd "$(dirname "$0")" && pwd)
tools="$ANDROID_HOME/build-tools/36.1.0"
platform="$ANDROID_HOME/platforms/android-36/android.jar"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/classes" "$work/assets"
cp "$source_dir/../../docs/where-winter-goes/the-last-ferry.html" "$work/assets/"
"$tools/aapt2" compile --dir "$source_dir/res" -o "$work/res.zip"
"$tools/aapt2" link -I "$platform" --manifest "$source_dir/AndroidManifest.xml" \
    --version-code "$1" --version-name "$2" -A "$work/assets" \
    -o "$work/app.apk" "$work/res.zip"

javac --release 8 -classpath "$platform" -d "$work/classes" \
    "$source_dir/WinterActivity.java"
"$tools/d8" --release --min-api 26 --lib "$platform" --output "$work" \
    "$work"/classes/com/maccam912/wherewintergoes/*.class
zip -q -j "$work/app.apk" "$work/classes.dex"
"$tools/zipalign" -f 4 "$work/app.apk" "$3"
"$tools/zipalign" -c 4 "$3"
