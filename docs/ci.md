# CI and local quality gates

`.github/workflows/lint.yml` runs on pushes to `main` and on pull requests; every check goes through `tests/lint.sh`, which `lefthook.yml` runs too, except the macOS job, which runs `tests/dmc-app.sh` directly:

- Profile matrix (`veberarnaud`, `emmett`, `dmc`: `home/.chezmoi.toml.tmpl` rendered with `execute-template --init` for the real hostname of each machine, macOS arm64, and used as the config): renders every template (`chezmoi diff`), shellcheck on every sh/bash file (rendered script templates, bash `modify_*`, `dot_local/bin`, `dot_claude/scripts`, `tests/*.sh`), `zsh -n` on the zsh files (`dot_z*`, `.zprofile.d`, `.zshenv.d`, `dot_aliases`), vint on the rendered vimrc
- TOML (taplo) and YAML (yamllint, relaxed) on the whole repository
- macOS job: `tests/dmc-app.sh`

chezmoi renders from the checkout being tested (worktrees included) with a throwaway config and state, never the user's config; `CI=1` makes `.chezmoiignore` skip the files rendered from 1Password, and an `op` stub fails any call left. Lefthook: `pre-commit` checks the staged files (shell, vint, taplo, yamllint), `pre-push` runs every CI check for all profiles except `tests/dmc-app.sh`. The tools come from the Homebrew script (`chezmoi`, `shellcheck`, `taplo`, `vint`, `yamllint`, `zsh`).
