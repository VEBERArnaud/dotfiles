# Repository structure

Full map of the repository. File naming prefixes (`dot_`, `private_`, `executable_`, `empty_`, `.tmpl`) are in [`.claude/rules/chezmoi.md`](../.claude/rules/chezmoi.md); the human overview is in [README.md](../README.md).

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
│   └── skills/               # Symlinks to ../../.agents/skills/<name>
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
