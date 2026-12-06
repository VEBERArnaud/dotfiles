# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is a personal dotfiles repository managed by [chezmoi](https://www.chezmoi.io/) (v2.70.0+), a dotfile manager that uses Go templating to handle multiple machines with different configurations. The repository configures a complete development environment for macOS, including shell (zsh with Prezto), editor (vim with vim-plug), terminal (Ghostty), terminal multiplexer (tmux), and various development tools.

## Repository Structure

```
dotfiles/
├── .chezmoiroot              # Points to "home" as source directory
├── .chezmoiversion           # Requires chezmoi 2.70.0+
├── .github/workflows/        # CI validation (templates per profile, shellcheck, linting, DMC.app tests)
├── lefthook.yml              # Local quality gates, same checks as CI (tests/lint.sh)
├── docs/dmc-host.md          # DMC host operations (instance, launch agents, upgrade, migration, menu bar app)
├── tests/lint.sh             # Checks shared by CI and lefthook (profiles rendered from .chezmoi.toml.tmpl per real hostname)
├── tests/dmc-app.sh          # Offline tests of the DMC.app install (stubbed gh/op/osascript, temp /Applications)
├── .agents/skills/           # Project skills (source, shared by Claude Code and Codex)
│   └── brew-add/             # /brew-add skill
├── .claude/                  # Project-scoped Claude Code config
│   ├── rules/chezmoi.md      # Chezmoi conventions for this repo
│   └── skills/               # Symlinks to ../.agents/skills/
└── home/                     # Source directory for all dotfiles
    ├── .chezmoi.toml.tmpl            # Main config with feature flags
    ├── .chezmoiexternal.toml         # External dependencies (zprezto, tpm, vim-plug)
    ├── .chezmoidata/                 # Data: dmc.toml (DMC.app version and sha256), agents.toml (plugins, MCP servers)
    ├── .chezmoiscripts/              # Automation scripts
    │   ├── editors/                  # Editor setup (vim, tmux plugins)
    │   ├── packages/                 # Package installation (brew, node, rust)
    │   ├── security/                 # GPG key import
    │   ├── system/darwin/            # macOS-specific scripts
    │   ├── tools/                    # Tool configuration (Claude, ngrok, gws, whisper)
    │   └── verify/                   # Post-apply validation
    ├── dot_claude/                   # Global Claude Code config (~/.claude/)
    │   ├── CLAUDE.md.tmpl            # User preferences (language, tools, stack)
    │   ├── modify_settings.json.tmpl # Permissions and hooks (modify script)
    │   ├── scripts/executable_hook.sh # Lefthook quality gates, Orca worktrees and main checkout guard
    │   ├── scripts/executable_statusline.sh # Status line: model, location, context, cost, limits
    │   ├── rules/                    # Modular instructions
    │   │   ├── git.md                # Git conventions
    │   │   ├── shell.md              # Shell scripting conventions
    │   │   └── security.md           # Security rules
    │   └── skills/                   # Symlinks to ~/.agents/skills/
    ├── dot_agents/skills/            # Global custom skills (source, shared by Claude Code and Codex)
    │   ├── changelog/                # /changelog skill
    │   ├── claude-md/                # /claude-md skill (CLAUDE.md diet)
    │   ├── commit-conventional/      # /commit-conventional skill
    │   ├── lefthook/                 # /lefthook skill (recipes.md holds the per-ecosystem jobs)
    │   └── review/                   # /review skill
    ├── dot_codex/                    # Codex CLI config (~/.codex/): AGENTS.md, config.toml, skills
    ├── dot_config/                   # ~/.config/ files
    │   ├── dmc/private_api-key.tmpl  # DMC MCP API key, rendered from 1Password (600)
    │   ├── context7/private_api-key.tmpl # Context7 MCP API key, rendered from 1Password (600)
    │   ├── ghostty/config            # Ghostty terminal configuration
    │   └── starship.toml             # Starship prompt configuration
    ├── dot_local/bin/                # ~/.local/bin/ scripts (sesh-picker, wt-*, dmc-mcp-headers, context7-mcp-headers, dmc-backup, dmc-logrotate)
    ├── dot_zprofile.d/               # ~/.zprofile.d/ drop-in files (numbered)
    ├── dot_zshenv.d/                 # ~/.zshenv.d/ drop-in files
    ├── dot_ssh/                      # SSH config with 1Password integration
    └── [dotfiles...]                 # Shell, vim, tmux, git configurations
```

### Chezmoi File Naming Conventions

- `dot_` prefix → `.filename` (e.g., `dot_zshrc` → `~/.zshrc`)
- `empty_` prefix → creates empty file
- `.tmpl` suffix → Go template processed by chezmoi
- `private_` prefix → file with restricted permissions (600)
- `executable_` prefix → file with execute permission

## Template Variables

The configuration uses Go templates with variables defined in `.chezmoi.toml.tmpl`:

### OS/Architecture Flags

- `is_mac`, `is_linux`, `is_windows`, `is_unix`
- `is_apple_silicon` - True for ARM64 Macs

### User Flags (hostname-based)

- `user_veberarnaud` - Human user (GUI apps, personal tools)
- `user_emmett` - AI agent (headless, no GUI)
- `user_dmc` - DMC orchestrator host (headless, runs agent sessions)

### Project Flags (hostname-based)

- `project_personal` - Personal machines
- `project_dmc` - DMC project machines
- `project_emmett` - Emmett project machines
- `project_eurosport` - Eurosport work machines
- `project_mega_lap` - Mega Lap project machines
- `project_vbr_tech` - VBR Tech project machines

### Peripheral Flags (hostname-based)

- `has_elgato` - Elgato Stream Deck and Wave Link
- `has_insta360` - Insta360 Link webcam
- `has_scanner` - Fujitsu ScanSnap scanner

### SSH Key Flag (hostname-based)

- `has_ssh_key` - Host holding the Ed25519 key pair from 1Password (`~/.ssh/id_ed25519`, ignored elsewhere, checked by verify)

### Feature Flags (conditional installation)

- `with_android` - Android development environment (Android Studio, Temurin JDK)
- `with_aws` - AWS CLI and tools
- `with_consul` - HashiCorp Consul
- `with_docker` - Docker and related tools
- `with_javascript` - Node.js via nvm
- `with_nomad` - HashiCorp Nomad
- `with_packer` - HashiCorp Packer
- `with_rust` - Rust development environment
- `with_swift` - Swift development environment (enables Swift LSP plugin)
- `with_terraform` - Terraform infrastructure tools

## Key Components

### Shell Environment

- **zsh** with Prezto framework
- **Starship** prompt (modern, fast, cross-shell)
- **zoxide** for smart directory jumping (replaces z)
- **direnv** for per-directory environment variables
- **fzf** with ripgrep integration for fuzzy finding

### Terminal & Editor

- **Ghostty** terminal emulator (fast, modern)
- **vim** with vim-plug and 30+ plugins
- **tmux** with TPM (Tmux Plugin Manager)
- **delta** for enhanced git diffs

### Security & SSH

- SSH keys managed via **1Password** (Ed25519)
- GPG key auto-imported from 1Password
- Global SSH config with connection pooling
- Support for local overrides (`~/.ssh/config.local`)
- Headless hosts (`user_dmc`, `user_emmett`): `~/.ssh/authorized_keys` generated from the human machines' public keys in 1Password (`dot_ssh/private_authorized_keys.tmpl`); the whole file is managed, hand-added keys are removed

### Claude Code Configuration

Global user config deployed to `~/.claude/`:

- **CLAUDE.md.tmpl** - User preferences (French responses, English code, preferred tools)
- **modify_settings.json.tmpl** - Modify script: the keys it lists are enforced, every other key Claude Code writes (push notifications, `/config` toggles) passes through untouched. Model `opus[1m]` at `high` effort (`effortLevel`), auto-compact fixed at 400000 tokens (`autoCompactWindow`, the `auto` value for `opus[1m]`). Sessions connect to Remote Control at startup (`remoteControlAtStartup`; a `false` in a repository's `.claude/settings.json` opts that repository out), start in `auto` permission mode (a classifier reviews actions, deny rules still absolute; plan mode is asked for explicitly with `claude --permission-mode plan`), hardened permissions (minimal allow list) and hooks: lefthook gates run by `scripts/hook.sh` (`lefthook run pre-commit` before a `git commit`, `lefthook run pre-push` before Claude stops), no notification hook (Orca notifies on its own). A repository opts in by having a `lefthook.yml` or `lefthook-local.yml`; without one the gates are skipped. In a repository a running Orca manages, `hook.sh` also creates Claude's worktrees as Orca workspaces (`orca worktree create`, falling back to `wt-create`) and keeps the main checkout on its default branch (edits and branch-changing git commands denied there, see `documentation/git-worktrees.md`). Hooks calling `~/.orca/agent-hooks/` are kept next to the managed ones: Orca installs them at launch and keeps them in step with its version (same for `~/.codex/hooks.json`, left unmanaged). `user_veberarnaud` also gets `"theme": "custom:orca"`.
- **themes/orca.json**, **private_keybindings.json** - `user_veberarnaud` only: the Claude theme Orca derives from its terminal theme (re-add it if Orca rewrites it) and the `ctrl+alt+g` Orca agent view binding
- **scripts/statusline.sh** - Status line (`statusLine` in settings): model, repo or worktree and branch, context used, session cost, 5-hour and 7-day rate limits, colour-coded
- **rules/** - Modular instructions for git, shell, and security conventions
- **skills/** - Symlinks to the shared skills in `~/.agents/skills/` (`/changelog`, `/claude-md`, `/commit-conventional`, `/lefthook`, `/review`)
- **Orca skills** - `user_veberarnaud` only: `orchestration` and `orca-cli` are not vendored, they follow the installed Orca. `run_after_orca_skills.sh.tmpl` runs `orca skills install` on every apply (installs them, or updates them to the version Orca ships), which writes `~/.agents/skills/<name>` and links `~/.claude/skills/<name>`. chezmoi leaves these unmanaged folders alone (no `exact_` directory above them)

Plugins and MCP servers are listed once in `home/.chezmoidata/agents.toml`, from which `enabledPlugins`, the plugin scripts and the MCP scripts of both tools are generated. A server whose definition changed is removed and re-added; `removed_mcp_servers` (`chrome-devtools`, duplicate of Claude in Chrome; `dougs`, duplicate of the claude.ai Dougs connector) are removed from existing installs.

MCP servers configured via `run_after_claude_mcp.sh.tmpl`:
- **context7** - Up-to-date library documentation, remote server (`https://mcp.context7.com/mcp`). The key is not in the server entry: `headersHelper` runs `~/.local/bin/context7-mcp-headers`, which reads `~/.config/context7/api-key`, rendered from 1Password by chezmoi
- **qonto** - Qonto banking, remote server with OAuth (`user_veberarnaud` only)
- **plaud** - Plaud recordings and meeting notes, OAuth on first use (`user_veberarnaud` only)
- **finary** - Finary wealth data, remote read-only server with OAuth (`user_veberarnaud` only)
- **dmc** - The DMC instance's MCP endpoint (`<instance>/api/mcp`, the URL read from 1Password at apply time): runs, sessions, triggers and config of the orchestrator, `x-api-key` auth, on every host including the agent host that runs DMC. The key is not in the server entry: `headersHelper` runs `~/.local/bin/dmc-mcp-headers` on every connection, which reads `~/.config/dmc/api-key`, rendered from 1Password by chezmoi, so a rotation is a 1Password edit plus `chezmoi apply`
- **datadog** - Datadog EU observability with all toolsets, remote server with OAuth (`project_eurosport` only)

### Codex CLI Configuration

Global config deployed to `~/.codex/`, aligned with Claude Code:

- **AGENTS.md.tmpl** - Same preferences as `~/.claude/CLAUDE.md` (shared `preferences.md.tmpl`)
- **modify_private_config.toml.tmpl** - Enforces model (`gpt-6.2-astra`), reasoning effort (`high`), auto-compact threshold (`model_auto_compact_token_limit = 400000`, same as Claude Code, with `model_context_window = 872000`, the model's max, since the 272000 default would overflow first), approval and sandbox keys in `config.toml`, plus the MCP server sections of the servers with a headers helper in `agents.toml`: `dmc` (`url` from 1Password, `http_headers_helper` pointing at `~/.local/bin/dmc-mcp-headers`, absent in CI) and `context7` (`~/.local/bin/context7-mcp-headers`), since `codex mcp add` cannot declare a headers helper; the stdio-only keys an earlier definition left in those tables (`command`, `args`, `env`...) are dropped, their other keys (`enabled`, tool settings) are kept, app-owned sections pass through untouched
- **skills/** - Symlinks to the shared skills in `~/.agents/skills/`, plus `orchestration` and `orca-cli` for `user_veberarnaud` (installed by Orca, see above; `--agent codex` writes only the shared folder, so the `~/.codex/skills/` links come from chezmoi)
- The other MCP servers and the plugins via `run_after_codex_mcp.sh.tmpl` and `run_after_codex_plugins.sh.tmpl` (Codex reads Claude-format marketplaces; LSP plugins are Claude-only)

Skills live in a tool-neutral location so removing either tool does not break the other: global skills in `home/dot_agents/skills/` (deployed to `~/.agents/skills/`), project skills in `.agents/skills/`. Both `.claude/skills/` and `~/.codex/skills/` are symlinks to them.

## Scripts

### Pre-apply (`run_before_`)

- **`packages/run_before_darwin_homebrew.sh.tmpl`** - Installs Homebrew packages
  - Packages defined inline as Go template lists, installed with `brew bundle` (no separate Brewfile)
  - Conditional packages based on feature flags

### Post-apply (`run_after_`)

- **`packages/run_after_node.sh.tmpl`** - Installs Node.js LTS versions via nvm and the global packages of `dot_nvm/default-packages.tmpl`; `npm update -g` skips the held ones (`@dmc-ai/cli`, upgraded by hand)
- **`packages/run_after_rust.sh.tmpl`** - Installs Rust toolchains and components
- **`security/run_after_gpg_import.sh.tmpl`** - Imports GPG key from 1Password (only when the key is missing)
- **`system/darwin/run_after_autostart.sh.tmpl`** - Turns Docker Desktop autostart off, registers the Lasso and DMC.app login items (matched by path; only acts on what is missing)
- **`system/darwin/run_after_remote_access.sh.tmpl`** - Headless hosts: SSH, Screen Sharing check (System Settings only); DMC host: Wi-Fi off when wired, FileVault off, automatic login (only acts on what is missing)
- **`tools/run_after_claude_mcp.sh.tmpl`** - Claude Code MCP servers
- **`tools/run_after_claude_plugins.sh.tmpl`** - Claude Code plugins
- **`tools/run_after_codex_mcp.sh.tmpl`** - Codex CLI MCP servers (same as Claude Code)
- **`tools/run_after_codex_plugins.sh.tmpl`** - Codex CLI plugins (same marketplaces as Claude Code)
- **`tools/run_after_orca_skills.sh.tmpl`** - `user_veberarnaud`: installs or updates the Orca `orchestration` and `orca-cli` skills (`orca skills install`), warns and skips without `orca`
- **`tools/run_after_gws_auth.sh.tmpl`** - Google Workspace CLI auth
- **`tools/run_after_ngrok_authtoken.sh.tmpl`** - Ngrok auth token from 1Password
- **`tools/run_after_whisper_model.sh.tmpl`** - `user_emmett`: downloads the Whisper speech model when missing
- **`verify/run_after_verify.sh.tmpl`** - Validates deployment (files exist, commands work, syntax valid)

### On-change (`run_onchange_`)

- **`editors/run_onchange_after_vim_plugins.sh.tmpl`** - Installs vim-plug plugins, generates tmuxline
- **`editors/run_onchange_after_tmux_plugins.sh.tmpl`** - Installs the TPM plugins of `~/.tmux.conf` and removes unlisted ones, again when `dot_tmux.conf` changes; warns and skips without tmux or tpm
- **`system/darwin/run_onchange_after_apps.sh.tmpl`** - macOS app-level preferences, then restarts `cfprefsd`, Dock and Finder
- **`system/darwin/run_onchange_after_system_ui.sh.tmpl`** - macOS system & UI preferences, then restarts `cfprefsd`, SystemUIServer and ControlCenter
- **`system/darwin/run_onchange_after_dmc_app.sh.tmpl`** - `user_veberarnaud` Apple Silicon Macs: installs or updates `/Applications/DMC.app` from the private `dmc-ai/dmc` release pinned in `.chezmoidata/dmc.toml` (`gh` download, SHA-256 check, swap by rename), writes `baseURL` from 1Password, never touches the Keychain; warns instead of failing without `gh` or `op`
- **`tools/run_onchange_after_dmc_agent.sh.tmpl`** - DMC host: loads the `pw.veber.dmc` launch agent (`dmcli start` from `~/.local/share/dmc`), again (restarting DMC) when its rendered plist changes; it does not include `common.tmpl`, so only a plist change reruns it
- **`tools/run_onchange_after_dmc_maintenance_agents.sh.tmpl`** - DMC host: loads the `pw.veber.dmc-backup` (daily `~/.local/bin/dmc-backup` at 03:30, 7 gzipped `sqlite3 .backup` copies in `~/.local/share/dmc/backups`) and `pw.veber.dmc-logrotate` (daily `~/.local/bin/dmc-logrotate`, copy then truncate of `dmc.log`) launch agents, again when either rendered plist changes (no `common.tmpl` either); separate from the DMC agent so reloading them never restarts DMC

## Common Commands

```bash
# Preview changes without applying
chezmoi diff

# Apply all changes
chezmoi apply

# Apply with verbose output
chezmoi apply -v

# Force re-run all scripts and refresh externals
chezmoi apply --force --refresh-externals

# Preview rendered template
chezmoi cat ~/.zprofile

# Check available template data
chezmoi data

# Edit and apply immediately
chezmoi edit --apply ~/.zshrc

# Add new file to chezmoi
chezmoi add ~/.newfile

# Debug template rendering
chezmoi execute-template '{{ .is_mac }}'

# Test the DMC.app install script (touches nothing outside a temp dir)
tests/dmc-app.sh

# Run a CI check locally (profile: veberarnaud, emmett, dmc or all)
tests/lint.sh templates all
```

## Local Overrides

Machine-specific configurations that are not tracked in git:

- `~/.zshrc.local` - Shell customizations
- `~/.zshenv.local` - Environment variables
- `~/.aliases.local` - Custom aliases
- `~/.gitconfig.local` - Git settings
- `~/.ssh/config.local` - Private SSH hosts

## External Dependencies

Managed via `.chezmoiexternal.toml` with 720h (30 day) refresh for non-pinned:

- **zprezto** - Zsh framework
- **tpm** - Tmux Plugin Manager
- **vim-plug** - Vim plugin manager

## CI/CD

`.github/workflows/lint.yml` runs on pushes to `main` and on pull requests; every check goes through `tests/lint.sh`, which `lefthook.yml` runs too:

- Profile matrix (`veberarnaud`, `emmett`, `dmc`: `home/.chezmoi.toml.tmpl` rendered with `execute-template --init` for the real hostname of each machine, macOS arm64, and used as the config): renders every template (`chezmoi diff`), shellcheck on every sh/bash file (rendered script templates, bash `modify_*`, `dot_local/bin`, `dot_claude/scripts`, `tests/*.sh`), `zsh -n` on the zsh files (`dot_z*`, `.zprofile.d`, `.zshenv.d`, `dot_aliases`), vint on the rendered vimrc
- TOML (taplo) and YAML (yamllint, relaxed) on the whole repository
- macOS job: `tests/dmc-app.sh`

chezmoi renders from the checkout being tested (worktrees included) with a throwaway config and state, never the user's config; `CI=1` makes `.chezmoiignore` skip the files rendered from 1Password, and an `op` stub fails any call left. Lefthook: `pre-commit` checks the staged files (shell, vint, taplo, yamllint), `pre-push` runs every CI check for all profiles except `tests/dmc-app.sh`. The tools come from the Homebrew script (`chezmoi`, `shellcheck`, `taplo`, `vint`, `yamllint`, `zsh`).

## Adding New Packages

1. Edit `home/.chezmoiscripts/packages/run_before_darwin_homebrew.sh.tmpl`
2. Add to appropriate list: `$brews`, `$casks`, or conditional blocks
3. Run `chezmoi apply` to install

## Initial Setup

```bash
# Set computer name
export NAME="<hostname>"
sudo scutil --set ComputerName "${NAME}"
sudo scutil --set LocalHostName "${NAME}"
sudo scutil --set HostName "${NAME}"

# Install Xcode CLI tools
xcode-select --install

# Install Homebrew
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install chezmoi
brew install chezmoi

# Setup 1Password CLI (required for SSH/GPG keys and Claude MCP API keys)
brew install --cask 1password-cli
op account add
eval $(op signin)

# Apply dotfiles
chezmoi init --apply veberarnaud

# Set zsh as default shell
which zsh | sudo tee -a /etc/shells
chsh -s $(which zsh)
```

## Important Notes

- Source directory is `home/` (not repo root) as specified in `.chezmoiroot`
- Requires chezmoi 2.70.0+ (specified in `.chezmoiversion`)
- 1Password CLI is required for SSH keys, GPG key import, and Claude MCP API keys
- Scripts with `run_onchange_` prefix only re-run when their content changes
- Post-apply verification script checks critical files and commands
- Claude Code global config (`~/.claude/`) is deployed via `home/dot_claude/`
- Project-scoped Claude config (`.claude/`) contains repo-specific rules and skills
