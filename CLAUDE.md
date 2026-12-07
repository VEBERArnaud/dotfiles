# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is a personal dotfiles repository managed by [chezmoi](https://www.chezmoi.io/) (v2.70.0+), a dotfile manager that uses Go templating to handle multiple machines with different configurations. The repository configures a complete development environment for macOS, including shell (zsh with Prezto), editor (vim with vim-plug), terminal (Ghostty), terminal multiplexer (tmux), and various development tools.

Machines are told apart by hostname: `home/.chezmoi.toml.tmpl` sets the user, project, peripheral, SSH key and feature flags of each host (identity model in [README.md](README.md#identity-model)).

## Commands

```bash
# Run a CI check locally (profile: veberarnaud, emmett, dmc or all)
tests/lint.sh templates all

# Test the DMC.app install script (touches nothing outside a temp dir)
tests/dmc-app.sh

# Local quality gates, run before opening a PR
lefthook run pre-push --force
```

The chezmoi commands (`diff`, `apply`, `cat`, `data`, `execute-template`...) are listed in [`.claude/rules/chezmoi.md`](.claude/rules/chezmoi.md).

## Repository map

```
dotfiles/
├── .github/workflows/   # CI: tests/lint.sh per profile, macOS job runs tests/dmc-app.sh (docs/ci.md)
├── lefthook.yml         # Local quality gates, same checks as CI
├── tests/               # lint.sh (CI checks per profile), dmc-app.sh (DMC.app install)
├── docs/, documentation/  # Reference pages (see "Docs" below)
├── .agents/skills/      # Project skills (/brew-add), linked from .claude/skills/
├── .claude/rules/       # chezmoi.md: conventions for home/ and the skills
└── home/                # chezmoi source directory
    ├── .chezmoi.toml.tmpl     # Host identity and feature flags
    ├── .chezmoidata/          # dmc.toml (DMC.app pin, run_onchange_after_dmc_app), agents.toml (plugins, MCP servers)
    ├── .chezmoiscripts/       # run_before_ / run_after_ / run_onchange_ scripts (docs/scripts.md)
    ├── dot_claude/, dot_codex/  # Claude Code and Codex config (docs/agents.md)
    ├── dot_agents/skills/     # Global skills shared by Claude Code and Codex
    └── dot_*                  # Shell, vim, tmux, git, ssh, ~/.config, ~/.local/bin
```

Full annotated tree: [docs/structure.md](docs/structure.md).

## Conventions

- Read [`.claude/rules/chezmoi.md`](.claude/rules/chezmoi.md) before editing `home/`, `.agents/` or `.claude/skills/`: file naming prefixes, template variables, the required script header (`set -euo pipefail` + `{{ template "common.tmpl" . }}`; the two DMC launch-agent scripts leave `common.tmpl` out on purpose, so a helper edit never reruns them and restarts DMC), `common.tmpl` helpers, skills, MCP servers and plugins. Claude Code loads it on its own for those paths; other agents open it.
- **Claude Code + Codex parity (hard rule)**: Claude Code and Codex are kept in sync. Any change to one must ship with its counterpart in the same commit (skills, MCP servers, plugins, settings: `home/dot_claude/` and `home/dot_codex/`).
- Skill sources live in `home/dot_agents/skills/` (global) or `.agents/skills/` (project), with symlinks for each tool: never put a skill source under `dot_claude/` or `dot_codex/`.
- API keys never go on a command line: a headers helper in `~/.local/bin` reads the key from a 600 file rendered from 1Password (`~/.config/<server>/api-key`).
- New Homebrew package or Mac App Store app: use the `/brew-add` skill (edits `home/.chezmoiscripts/packages/run_before_darwin_homebrew.sh.tmpl`: `$brews`, `$casks`, `$mas_apps` or a conditional block), then `chezmoi apply` installs it.
- Machine-specific overrides stay out of git (`~/.zshrc.local`, `~/.zshenv.local`, `~/.aliases.local`, `~/.gitconfig.local`, `~/.ssh/config.local`): see [README.md](README.md#local-overrides).
- Every change keeps `tests/lint.sh` and lefthook green; what CI checks is in [docs/ci.md](docs/ci.md).

## Docs

- `AGENTS.md`: symlink to this file, so Codex reads the same brief
- [README.md](README.md): human entry point, new machine setup (Quick Start), identity model, adding a machine, headless and DMC hosts
- [docs/structure.md](docs/structure.md): full annotated repository tree
- [docs/scripts.md](docs/scripts.md): every chezmoi script and what it does
- [docs/agents.md](docs/agents.md): Claude Code and Codex configuration (settings, hooks, status line, skills, MCP servers)
- [docs/ci.md](docs/ci.md): CI workflow and lefthook gates
- [docs/dmc-host.md](docs/dmc-host.md): DMC host operations (instance, launch agents, upgrade, migration, menu bar app)
- [documentation/shell-environment.md](documentation/shell-environment.md): zsh, drop-in directories, shell components
- [documentation/vim-setup.md](documentation/vim-setup.md): vim plugins, settings, key bindings
- [documentation/git-worktrees.md](documentation/git-worktrees.md): `wt`/`wtd` worktrees, Orca workspaces, main checkout guard
- [documentation/ssh-gpg-1password.md](documentation/ssh-gpg-1password.md): SSH config, keys and GPG import from 1Password
- [documentation/macos-preferences.md](documentation/macos-preferences.md): macOS preference scripts

## Important Notes

- Source directory is `home/` (not repo root) as specified in `.chezmoiroot`
- Requires chezmoi 2.70.0+ (specified in `.chezmoiversion`)
- 1Password CLI is required for SSH keys, GPG key import, and Claude MCP API keys
- Scripts with `run_onchange_` prefix only re-run when their content changes
- Post-apply verification script checks critical files and commands
- Claude Code global config (`~/.claude/`) is deployed via `home/dot_claude/`
- Project-scoped Claude config (`.claude/`) contains repo-specific rules and skills
