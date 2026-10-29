#!/usr/bin/env bash
# Pulls QBCore + deps into resources/[qb] per resources.txt, plus release builds of ox_lib and oxmysql.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST="resources/[qb]"
UPDATE=0; [[ "${1:-}" == "--update" ]] && UPDATE=1
mkdir -p "$DEST"

while IFS='|' read -r name repo ref; do
  [[ -z "${name// }" || "${name:0:1}" == "#" ]] && continue
  dir="$DEST/$name"
  if [[ -d "$dir/.git" ]]; then
    if (( UPDATE )); then
      echo ">> updating $name@$ref"
      git -C "$dir" fetch --depth 1 origin "$ref" && git -C "$dir" checkout -q FETCH_HEAD
    else
      echo "-- $name present (use --update)"
    fi
  else
    echo ">> cloning $name@$ref"
    git clone --depth 1 --branch "$ref" "$repo" "$dir"
  fi
done < resources.txt

# Install the official release archive: source checkouts omit the built UI and bundled require resource.
OX_LIB_VERSION="v3.41.0"
OX_LIB_MARKER="$DEST/.ox_lib-release-$OX_LIB_VERSION"
if [[ ! -f "$OX_LIB_MARKER" || ! -f "$DEST/ox_lib/web/build/index.html" || ! -f "$DEST/require/fxmanifest.lua" || $UPDATE -eq 1 ]]; then
  echo ">> installing ox_lib $OX_LIB_VERSION release (includes require)"
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/ox_lib.zip" "https://github.com/overextended/ox_lib/releases/download/$OX_LIB_VERSION/ox_lib.zip"
  mkdir -p "$tmp/unpack"
  unzip -q "$tmp/ox_lib.zip" -d "$tmp/unpack"

  ox_manifest=$(find "$tmp/unpack" -type f -name fxmanifest.lua -exec grep -lE "^[[:space:]]*name[[:space:]]+['\"]ox_lib['\"]" {} + | head -n 1 || true)
  require_manifest=$(find "$tmp/unpack" -type f -name fxmanifest.lua -exec grep -lE "^[[:space:]]*(name|provide)[[:space:]]+['\"]require['\"]" {} + | head -n 1 || true)
  [[ -n "$ox_manifest" && -n "$require_manifest" ]] || { echo "ox_lib release archive is missing ox_lib or require"; rm -rf "$tmp"; exit 1; }

  ox_source="$(dirname "$ox_manifest")"
  require_source="$(dirname "$require_manifest")"
  [[ -f "$ox_source/web/build/index.html" ]] || { echo "ox_lib release archive is missing its built UI"; rm -rf "$tmp"; exit 1; }

  rm -rf "$DEST/ox_lib" "$DEST/require" "$OX_LIB_MARKER"
  cp -a "$ox_source" "$DEST/ox_lib"
  cp -a "$require_source" "$DEST/require"
  touch "$OX_LIB_MARKER"
  rm -rf "$tmp"
fi

if [[ ! -d "$DEST/oxmysql" || $UPDATE -eq 1 ]]; then
  echo ">> fetching oxmysql (latest release)"
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/ox.zip" https://github.com/overextended/oxmysql/releases/latest/download/oxmysql.zip
  rm -rf "$DEST/oxmysql" && unzip -q "$tmp/ox.zip" -d "$DEST" && rm -rf "$tmp"
fi
echo "Done. Next: database + secrets.cfg (see README)."
