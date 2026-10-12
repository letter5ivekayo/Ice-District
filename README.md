# Test City (QBCore)

A reproducible FiveM **QBCore** development/test server. Clone, run one script, and you have a working test city.

The repo tracks only *your* config and custom resources. Upstream QBCore resources are pulled in by a setup script (listed in `resources.txt`), and secrets never get committed.

## Requirements
- FiveM server artifacts (Windows or Linux): https://runtime.fivem.net/artifacts/fivem/
- A free license key: https://keymaster.fivem.net
- Git, curl, unzip
- Docker (for the MariaDB database) *or* your own MariaDB/MySQL 10.5+

## Quick start
```bash
git clone https://github.com/<you>/testcity.git && cd testcity

# 1. Pull QBCore + dependencies into resources/[qb]
./scripts/setup.sh            # Windows: ./scripts/setup.ps1

# 2. Start the database and import the QBCore schema
docker compose -f database/docker-compose.yml up -d
./scripts/import-db.sh

# 3. Add secrets
cp secrets.cfg.example secrets.cfg    # license key, DB string, your admin identifier

# 4. Run from the repo root (path to your FXServer binary)
/path/to/FXServer +exec server.cfg
```
Connect from the FiveM client with `connect localhost:30120`.

## Making yourself admin
Put your identifier in `secrets.cfg`: `add_principal identifier.license:xxxx qbcore.god`
(join once and check the server console to see your license identifier).

## Repo layout
```
server.cfg              committed config (no secrets)
secrets.cfg.example     template for secrets.cfg (git-ignored)
resources.txt           upstream resources + refs
resources/[qb]/         downloaded by setup.sh (git-ignored)
resources/[local]/      YOUR custom resources (tracked)
scripts/                setup + DB helpers
database/               docker-compose for MariaDB
.github/                CI, issue + PR templates
```

## Custom resource: `testcity-core`
Dev commands (god permission): `/tc_heal`, `/tc_money <amount>`, `/tc_car <model>`, `/tc_tp <x> <y> <z>`, `/tc_coords`.

## Workflow
- `main` is always runnable. Work on `feature/*` branches, open a PR, CI must pass.
- Update upstream: change refs in `resources.txt` (pin tags/commits for stability), run `./scripts/setup.sh --update`, test, commit.
- Never commit `secrets.cfg`, `cache/`, `txData/`, or downloaded `[qb]` resources.

See [CONTRIBUTING.md](CONTRIBUTING.md).
