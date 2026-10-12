# Contributing
1. Branch from `main`: `feature/<name>` or `fix/<name>`.
2. Keep custom code in `resources/[local]/`. Don't edit `resources/[qb]/` (it's re-downloaded) - fork upstream and point `resources.txt` at your fork instead.
3. Run `luacheck "resources/[local]"` before pushing.
4. Use clear commit messages (`feat:`, `fix:`, `chore:`).
5. Open a PR; CI must pass.
