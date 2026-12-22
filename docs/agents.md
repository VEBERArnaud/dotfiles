# Claude Code and Codex configuration

Reference for `home/dot_claude/`, `home/dot_codex/` and the shared skills. The conventions to follow when changing them are in [`.claude/rules/chezmoi.md`](../.claude/rules/chezmoi.md) (section "AI agents").

## Claude Code Configuration

Global user config deployed to `~/.claude/`:

- **CLAUDE.md.tmpl** - User preferences (French responses, English code, preferred tools)
- **modify_settings.json.tmpl** - Modify script: the keys it lists are enforced, every other key Claude Code writes (push notifications, `/config` toggles) passes through untouched. Model `claude-opus-5-6[1m]` (Opus 5.6) at `high` effort (`effortLevel`), auto-compact fixed at 400000 tokens (`autoCompactWindow`, the `auto` value for a 1M-context Opus). Sessions connect to Remote Control at startup (`remoteControlAtStartup`; a `false` in a repository's `.claude/settings.json` opts that repository out), start in `auto` permission mode (a classifier reviews actions, deny rules still absolute; plan mode is asked for explicitly with `claude --permission-mode plan`), hardened permissions (minimal allow list) and hooks: lefthook gates run by `scripts/hook.sh` (`lefthook run pre-commit` before a `git commit`, `lefthook run pre-push` before Claude stops), no notification hook (Orca notifies on its own). A repository opts in by having a `lefthook.yml` or `lefthook-local.yml`; without one the gates are skipped. In a repository a running Orca manages, `hook.sh` also creates Claude's worktrees as Orca workspaces (`orca worktree create`, falling back to `wt-create`) and keeps the main checkout on its default branch (edits and branch-changing git commands denied there, see `documentation/git-worktrees.md`). Hooks calling `~/.orca/agent-hooks/` are kept next to the managed ones: Orca installs them at launch and keeps them in step with its version (same for `~/.codex/hooks.json`, left unmanaged). `user_veberarnaud` also gets `"theme": "custom:orca"`.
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

## Codex CLI Configuration

Global config deployed to `~/.codex/`, aligned with Claude Code:

- **AGENTS.md.tmpl** - Same preferences as `~/.claude/CLAUDE.md` (shared `preferences.md.tmpl`)
- **modify_private_config.toml.tmpl** - Enforces model (`gpt-6.3-astra`), reasoning effort (`high`), auto-compact threshold (`model_auto_compact_token_limit = 400000`, same as Claude Code, with `model_context_window = 872000`, the model's max, since the 272000 default would overflow first), approval and sandbox keys in `config.toml`, plus the MCP server sections of the servers with a headers helper in `agents.toml`: `dmc` (`url` from 1Password, `http_headers_helper` pointing at `~/.local/bin/dmc-mcp-headers`, absent in CI) and `context7` (`~/.local/bin/context7-mcp-headers`), since `codex mcp add` cannot declare a headers helper; the stdio-only keys an earlier definition left in those tables (`command`, `args`, `env`...) are dropped, their other keys (`enabled`, tool settings) are kept, app-owned sections pass through untouched
- **skills/** - Symlinks to the shared skills in `~/.agents/skills/`, plus `orchestration` and `orca-cli` for `user_veberarnaud` (installed by Orca, see above; `--agent codex` writes only the shared folder, so the `~/.codex/skills/` links come from chezmoi)
- The other MCP servers and the plugins via `run_after_codex_mcp.sh.tmpl` and `run_after_codex_plugins.sh.tmpl` (Codex reads Claude-format marketplaces; LSP plugins are Claude-only)

Skills live in a tool-neutral location so removing either tool does not break the other: global skills in `home/dot_agents/skills/` (deployed to `~/.agents/skills/`), project skills in `.agents/skills/`. Both `.claude/skills/` and `~/.codex/skills/` are symlinks to them.
