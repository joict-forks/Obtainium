#!/usr/bin/env bash
# test.sh <upstream checkout>: upstream's tests, with the ones our patches add.
set -euo pipefail
recipe=$(cd "$(dirname "$0")" && pwd)
cd "$1"
# Upstream wants every text in every language. The patch has only English and Dutch, because the other
# languages change with nearly every release and would conflict; the app shows English for those.
ours='["shizukuThroughPackageInstaller","throughPackageInstallerRequiresShizuku","throughPackageInstallerSingleApk"]'
for f in assets/translations/*.json; do
  case "$(basename "$f")" in en.json | package*) continue ;; esac
  jq --argjson ours "$ours" --slurpfile en assets/translations/en.json \
    '. as $l | reduce $ours[] as $k ($l; if has($k) then . else .[$k] = $en[0][$k] end)' "$f" > "$f.new"
  mv "$f.new" "$f"
done
"$recipe/flutter.sh" test
