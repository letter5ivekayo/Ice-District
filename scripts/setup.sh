#!/usr/bin/env bash
# Pulls QBCore + deps into resources/[qb] per resources.txt, and oxmysql from releases.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST="resources/[qb]"
UPDATE=0; [[ "${1:-}" == "--update" ]] && UPDATE=1
mkdir -p "$DEST"

while IFS='|' read -r name repo ref; do
  [[ -z "${name// }" || "$name" == \#* ]] && continue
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

if [[ ! -d "$DEST/oxmysql" || $UPDATE -eq 1 ]]; then
  echo ">> fetching oxmysql (latest release)"
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/ox.zip" https://github.com/overextended/oxmysql/releases/latest/download/oxmysql.zip
  rm -rf "$DEST/oxmysql" && unzip -q "$tmp/ox.zip" -d "$DEST" && rm -rf "$tmp"
fi
echo "Done. Next: database + secrets.cfg (see README)."
