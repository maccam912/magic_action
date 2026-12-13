#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

assets=(
    Where-Winter-Goes-Android.apk
    Where-Winter-Goes.html
    Vesperwake-Android.apk
    Vesperwake-Linux-x64.tar.gz
    Vesperwake-Windows-x64.zip
    Vesperwake-macOS.zip
)
for directory in releases/*; do
    name=${directory##*/}
    code=${name%%-*}
    commit=${name#*-}
    [[ "$code" =~ ^[1-9][0-9]*$ && "$commit" =~ ^[0-9a-f]{40}$ ]]
    tag="v0.1.$code"
    title="Where Winter Goes + Vesperwake v0.1.$code"
    notes="## Where Winter Goes · Two playable scenes

* Android — install Where-Winter-Goes-Android.apk. The prototype runs offline and installs alongside Vesperwake.
* Other platforms — download Where-Winter-Goes.html and open the file in a browser.
* After The Last Ferry, choose **Months later** to play Seven Bells.

## Vesperwake

* Android phones and tablets (ARM) — install Vesperwake-Android.apk. Later builds update the same app.
* Windows x64 — extract the ZIP, then run Vesperwake.exe.
* Linux x64 — extract the tar.gz, then run ./Vesperwake.x86_64.
* macOS Universal — unzip the app. This build uses ad hoc signing and has no Apple notarization.

From commit $commit"

    # A retry can complete an interrupted draft. Leave published builds intact.
    if draft=$(gh release view "$tag" --json isDraft --jq .isDraft); then
        [[ "$draft" == true ]] || continue
    else
        gh release create "$tag" --target "$commit" --draft --title "$title" --notes "$notes"
    fi

    (
        cd "$directory"
        sha256sum --strict --check SHA256SUMS.txt
        gh release upload "$tag" "${assets[@]}" SHA256SUMS.txt --clobber
    )
    gh release edit "$tag" --title "$title" --notes "$notes" --draft=false --latest=false
done
