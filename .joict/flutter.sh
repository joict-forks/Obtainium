#!/usr/bin/env bash
# flutter.sh <arguments>: runs the Flutter version upstream pins in its .flutter submodule, in the current checkout.
set -euo pipefail
url=https://github.com/flutter/flutter.git
commit=$(git ls-tree HEAD .flutter | awk '{print $3}')
home="${RUNNER_TEMP:?}/flutter-$commit"
if [ ! -x "$home/bin/flutter" ]; then
  # By tag: Flutter reads its own version from it, and pub checks that version.
  tag=$(git ls-remote --tags "$url" | awk -v c="$commit" '$1 == c && !tag { tag = $2; sub("refs/tags/", "", tag); sub(/\^\{\}$/, "", tag) } END { print tag }')
  [ -n "$tag" ] || { echo "::error::no Flutter release at $commit" >&2; exit 1; }
  git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" "$url" "$home" >&2
  [ "$(git -C "$home" rev-parse HEAD)" = "$commit" ] || { echo "::error::Flutter $tag is not $commit" >&2; exit 1; }
fi
export FLUTTER_SUPPRESS_ANALYTICS=true
exec "$home/bin/flutter" "$@"
