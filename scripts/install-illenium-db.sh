#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

SQL_DIR="resources/[qb]/illenium-appearance/sql"
[[ -d "$SQL_DIR" ]] || { echo "Run scripts/setup.sh first"; exit 1; }
[[ "$(docker inspect -f '{{.State.Running}}' testcity-db)" == true ]] || {
  echo "Start the testcity-db container first"
  exit 1
}

for file in playerskins.sql player_outfits.sql player_outfit_codes.sql; do
  [[ -f "$SQL_DIR/$file" ]] || { echo "Missing $SQL_DIR/$file"; exit 1; }
  echo ">> applying $file (CREATE TABLE IF NOT EXISTS; existing tables/data are preserved)"
  docker exec -i testcity-db sh -c 'exec mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" "$MARIADB_DATABASE"' < "$SQL_DIR/$file"
done

echo "Illenium Appearance database tables are ready."
