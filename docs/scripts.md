# chezmoi scripts

Scripts in `home/.chezmoiscripts/`. The header every script needs and the helpers of `common.tmpl` are in [`.claude/rules/chezmoi.md`](../.claude/rules/chezmoi.md) (section "Scripts"); the two DMC launch-agent scripts below (`run_onchange_after_dmc_agent`, `run_onchange_after_dmc_maintenance_agents`) leave `common.tmpl` out on purpose, so a helper edit never reruns them and restarts DMC.

## Pre-apply (`run_before_`)

- **`packages/run_before_darwin_homebrew.sh.tmpl`** - Installs Homebrew packages, then uninstalls the ones not in its lists (`brew bundle cleanup --force`)
  - Packages defined inline as Go template lists, installed with `brew bundle` (no separate Brewfile)
  - Conditional packages based on feature flags

## Post-apply (`run_after_`)

- **`packages/run_after_node.sh.tmpl`** - Installs Node.js LTS versions via nvm (uninstalls older versions, keeping the newest of each LTS line) and the global packages of `dot_nvm/default-packages.tmpl`; `npm update -g` skips the held ones (`@dmc-ai/cli`, upgraded by hand)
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

## On-change (`run_onchange_`)

- **`editors/run_onchange_after_vim_plugins.sh.tmpl`** - Installs vim-plug plugins, generates tmuxline
- **`editors/run_onchange_after_tmux_plugins.sh.tmpl`** - Installs the TPM plugins of `~/.tmux.conf` and removes unlisted ones, again when `dot_tmux.conf` changes; warns and skips without tmux or tpm
- **`system/darwin/run_onchange_after_apps.sh.tmpl`** - macOS app-level preferences, then restarts `cfprefsd`, Dock and Finder
- **`system/darwin/run_onchange_after_system_ui.sh.tmpl`** - macOS system & UI preferences, then restarts `cfprefsd`, SystemUIServer and ControlCenter
- **`system/darwin/run_onchange_after_dmc_app.sh.tmpl`** - `user_veberarnaud` Apple Silicon Macs: installs or updates `/Applications/DMC.app` from the private `dmc-ai/dmc` release pinned in `.chezmoidata/dmc.toml` (`gh` download, SHA-256 check, swap by rename), writes `baseURL` from 1Password, never touches the Keychain; warns instead of failing without `gh` or `op`
- **`tools/run_onchange_after_dmc_agent.sh.tmpl`** - DMC host: loads the `pw.veber.dmc` launch agent (`dmcli start` from `~/.local/share/dmc`), again (restarting DMC) when its rendered plist changes; it does not include `common.tmpl`, so only a plist change reruns it
- **`tools/run_onchange_after_dmc_maintenance_agents.sh.tmpl`** - DMC host: loads the `pw.veber.dmc-backup` (daily `~/.local/bin/dmc-backup` at 03:30, 7 gzipped `sqlite3 .backup` copies in `~/.local/share/dmc/backups`) and `pw.veber.dmc-logrotate` (daily `~/.local/bin/dmc-logrotate`, copy then truncate of `dmc.log`) launch agents, again when either rendered plist changes (no `common.tmpl` either); separate from the DMC agent so reloading them never restarts DMC
