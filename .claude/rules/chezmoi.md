---
paths:
  - "home/**"
  - ".agents/**"
  - ".claude/skills/**"
---

# Chezmoi conventions

## Repository structure

- Source directory: `home/` (defined in `.chezmoiroot`)
- Chezmoi version required: see `.chezmoiversion`

## File naming conventions

- `dot_` prefix → `.filename` (e.g., `dot_zshrc` → `~/.zshrc`)
- `private_` prefix → restricted permissions (600)
- `executable_` prefix → executable permission
- `empty_` prefix → creates empty file
- `.tmpl` suffix → Go template processed by chezmoi

## Shell drop-in directories (zprofile.d, zshenv.d)

Files are sourced in alphabetical order via `*.sh(N)` glob. Use numeric prefixes to control load order:

| Range   | Category           | Examples                          |
|---------|--------------------|-----------------------------------|
| `00-09` | Base environment   | locale, editor, path, pager, terminal |
| `10-19` | Package managers   | homebrew                          |
| `20-29` | Languages/runtimes | dotenv, javascript, rust, docker, android |
| `30-39` | Databases/services | (none)                            |
| `40-49` | Shell tools        | fzf, CLI tokens                   |
| `50-79` | (reserved)         |                                   |
| `80-89` | Cleanup/system     | tmpdir                            |
| `90-99` | Local overrides    | source ~/.zshenv.local            |

- Static files: `NN-name.sh`
- Templated files: `NN-name.sh.tmpl` (chezmoi renders, guards produce empty file if condition is false)
- Files holding a token: `private_` prefix (mode 600)
- Hooks and shell functions (direnv, zoxide, nvm `chpwd`) go in `dot_zshrc.tmpl`: nested non-login shells do not read `zprofile.d`
- Renamed or removed drop-in: add the old target path to `home/.chezmoiremove`

## Template variables

Available in `.tmpl` files via `{{ .variable }}`:

### OS & Architecture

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

- `has_bambu` - Bambu Lab 3D printer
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

### Pinned data

- `.dmc.app.version`, `.dmc.app.sha256`: DMC.app release, from `home/.chezmoidata/dmc.toml`
- `.agents.marketplaces`, `.agents.plugins`, `.agents.mcp_servers`, `.agents.removed_mcp_servers`: Claude Code and Codex plugins and MCP servers, from `home/.chezmoidata/agents.toml`

## Scripts

Located in `home/.chezmoiscripts/`:

### Naming convention

- `run_before_` → runs before applying
- `run_after_` → runs after applying
- `run_onchange_` → runs only when content changes

### Required in scripts

```bash
set -euo pipefail
{{ template "common.tmpl" . }}
```

Exception: `tools/run_onchange_after_dmc_agent.sh.tmpl` and `tools/run_onchange_after_dmc_maintenance_agents.sh.tmpl` leave `common.tmpl` out on purpose: only a change of their rendered plists reruns them, so a helper edit never restarts DMC.

### Available functions from common.tmpl

- `log_info`, `log_success`, `log_warn`, `log_error`
- `check_command`
- `op_ready "<what>"`: 1Password CLI installed and signed in, else warns that `<what>` is skipped and returns 1 (`op_ready "..." || exit 0`); check first whether there is work to do, so a normal apply makes no `op` call
- `brew_shellenv`: loads the Homebrew environment (`HOMEBREW_PREFIX`, `PATH`), returns 1 without brew
- `retry` (with exponential backoff)

## AI agents (Claude Code + Codex)

Claude Code and Codex are kept in sync. Any change to one must ship with its counterpart in the same commit.

### Skills

Skills are tool-neutral: the source lives in a shared directory and each tool gets a symlink to it. Never put a skill source under `dot_claude/` or `dot_codex/`.

| Scope   | Source                        | Claude Code symlink                      | Codex symlink                           |
|---------|-------------------------------|------------------------------------------|-----------------------------------------|
| Global  | `home/dot_agents/skills/<n>/` | `home/dot_claude/skills/symlink_<n>.tmpl` | `home/dot_codex/skills/symlink_<n>.tmpl` |
| Project | `.agents/skills/<n>/`         | `.claude/skills/<n>` → `../../.agents/skills/<n>` | read natively            |

Symlink template content (one line, no trailing newline):

```
{{ .chezmoi.homeDir }}/.agents/skills/<n>
```

### MCP servers

Add a `[[agents.mcp_servers]]` entry to `home/.chezmoidata/agents.toml` (`type` stdio or http, `when` for a flag): `tools/run_after_claude_mcp.sh.tmpl` (`claude mcp add-json --scope user`) and `tools/run_after_codex_mcp.sh.tmpl` (`codex mcp add`) are generated from it. A server whose definition changed is removed and re-added; a server to drop goes to `removed_mcp_servers`, which the scripts remove from existing installs.

Remote HTTP servers: on the Codex side the `mcp_add_http` helper (`codex mcp add --url` blocks on an interactive OAuth login). OAuth login is done afterwards by the user: `/mcp` in Claude Code, `codex mcp login <name>` for Codex. API keys never go on a command line: a `headers_helper` script in `~/.local/bin` reads the key from a 600 file rendered from 1Password (`~/.config/<server>/api-key`, listed in `.chezmoiignore` for CI); Codex cannot declare a helper with `codex mcp add`, so those servers are written by `home/dot_codex/modify_private_config.toml.tmpl`.

### Plugins

Add a `[[agents.plugins]]` entry (and its `[[agents.marketplaces]]` if new) to `home/.chezmoidata/agents.toml`: `enabledPlugins` in `home/dot_claude/modify_settings.json.tmpl` and both plugin scripts are generated from it. Codex reads Claude-format marketplaces (`.claude-plugin/marketplace.json`), so marketplace sources are shared. Exceptions: LSP plugins are Claude-only (`claude_only = true`); private marketplaces use the SSH URL on the Codex side (`codex` source).

## External dependencies

Defined in `home/.chezmoiexternal.toml`:

- **zprezto** - Zsh framework
- **tpm** - Tmux Plugin Manager
- **vim-plug** - Vim plugin manager

Rules:

- Use `refreshPeriod = "720h"` (30 days) for non-pinned
- Pin versions for critical tools (tpm, vim-plug)

## Common commands

```bash
# Preview changes without applying
chezmoi diff

# Apply all changes
chezmoi apply

# Apply with verbose output
chezmoi apply -v

# Apply without confirmation prompts and refresh externals (run_onchange_ scripts still rerun only when their content changes)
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
```
