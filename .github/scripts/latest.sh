#!/usr/bin/env bash
set -euo pipefail
# Overlapping builds can finish out of order. Always select the highest published code.
latest=$(gh api --paginate --slurp 'repos/{owner}/{repo}/releases?per_page=100' |
    jq -r '[.[][] | select(.draft == false and .prerelease == false)
        | select(.tag_name | test("^v0[.]1[.][0-9]+$"))
        | (.name | capture("^(?:Where Winter Goes [+] )?Vesperwake v0[.]1[.](?<code>[0-9]+)$")) as $version
        | {tag: .tag_name, code: ($version.code | tonumber)}]
        | max_by(.code) | .tag // empty')
if [[ -n "$latest" ]]; then
    gh release edit "$latest" --latest
fi
