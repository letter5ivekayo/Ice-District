#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
SQL="resources/[qb]/qb-core/qbcore.sql"
[[ -f "$SQL" ]] || { echo "Run scripts/setup.sh first"; exit 1; }
docker exec -i testcity-db mariadb -uroot -ptestcity_root testcity < "$SQL"
echo "Imported $SQL"
