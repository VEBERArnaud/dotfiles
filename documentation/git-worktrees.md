# Git Worktrees

Git worktrees allow you to have multiple branches checked out simultaneously in separate directories. This is useful for:

- Reviewing PRs without losing your current work context
- Working on multiple features in parallel
- Making hotfixes while keeping your feature branch intact

## Directory Structure

```
~/Developer/src/github.com/org/repo/           # Main repo (main branch)
~/Developer/src/github.com/org/repo.wt/        # Worktree container
    feature-auth/                               # feature/auth branch
    hotfix-payment/                             # hotfix/payment branch
```

Branch names with slashes are converted to dashes: `feature/auth` -> `feature-auth`.

## Commands

| Command                      | Description                                             |
| ---------------------------- | ------------------------------------------------------- |
| `wt <branch>`                | Create/open worktree (`wt-create`), cd into it and open it in sesh (creates branch if needed) |
| `wt --no-create <branch>`    | Open worktree only if branch exists (error otherwise)   |
| `wt --no-switch <branch>`    | Create worktree, staying in the current directory and session |
| `wt --no-install <branch>`   | Create worktree without auto-installing deps            |
| `wt --no-envrc <branch>`     | Create worktree without auto-creating .envrc            |
| `wt --no-submodules <branch>` | Create worktree with empty submodule directories       |
| `wtd <branch>`               | Delete a linked worktree (`wt-remove`, never the main checkout), then its tmux session and local branch if merged (refuses uncommitted changes) |
| `wtd -f <branch>`            | Force delete worktree even with changes (branch still deleted only if merged) |
| `wtd --keep-branch <branch>` | Delete worktree but keep local branch                   |
| `git wl`                     | Native git worktree list                                |
| `Ctrl-a W`                   | Tmux worktree picker (fzf)                              |

## Workflow Examples

### Example 1: Review a Pull Request

You're working on `feature/dashboard` and need to review a colleague's PR on `feature/auth`:

```bash
# You're in ~/Developer/src/github.com/org/myapp working on feature/dashboard

# Create worktree and open in new tmux session
wt feature/auth
# Now in a tmux session for ~/Developer/src/github.com/org/myapp.wt/feature-auth

# Review the code, run tests
npm test

# Switch between sessions with sesh
# Ctrl-a T -> sesh picker shows all sessions
# Ctrl-a L -> quick switch to last session

# After PR is merged, cleanup
wtd feature/auth
```

### Example 2: Urgent Hotfix

You're deep into `feature/new-checkout` when a critical bug is reported:

```bash
# Create hotfix branch in a worktree and open in sesh
wt hotfix/payment-bug
# Now in a tmux session for ~/Developer/src/github.com/org/myapp.wt/hotfix-payment-bug

# Fix the bug
vim src/payment.js
npm test
git add -p && git commit -m "fix: handle null payment method"
git push origin hotfix/payment-bug

# Switch back to your feature work
# Ctrl-a L -> last session (feature/new-checkout)

# After hotfix is merged
wtd hotfix/payment-bug
```

### Example 3: Parallel Feature Development

Working on two related features that you switch between:

```bash
# Setup both worktrees (each opens in its own sesh session)
wt feature/api-v2
wt feature/client-v2

# Switch between sessions
# Ctrl-a T -> sesh picker shows both sessions
# Ctrl-a L -> quick switch to last session
# Ctrl-a W -> worktree-specific picker

# When done with a feature
wtd feature/api-v2
```

### Example 4: Create Worktree Without Switching

Sometimes you want to prepare a worktree without leaving your current context:

```bash
# Create worktree in background
wt --no-switch feature/auth

# Continue working on current branch...
# Later, switch to it
wt feature/auth  # Opens existing worktree in sesh
```

### Example 5: Using Tmux Keybindings

Inside tmux, you have dedicated keybindings:

| Keybinding | Description                        |
| ---------- | ---------------------------------- |
| `Ctrl-a T` | sesh: all sessions (tmux + zoxide) |
| `Ctrl-a W` | Worktree picker for current repo   |
| `Ctrl-a L` | Quick switch to last session       |
| `Ctrl-a S` | Connect sesh to current directory  |

The worktree picker (`Ctrl-a W`) shows a preview of recent commits for each worktree and displays status indicators:

- `☠ orphan` — remote branch deleted (requires cleanup)
- `✓ merged` — branch has been merged into main (cleanup candidate)
- `⬡ PR #N (CI ✓)` — open PR with passing CI
- `⬡ PR #N (CI ✗)` — open PR with failing CI
- `⬡ PR #N (CI ⏳)` — open PR with CI in progress
- `◇ draft #N` — draft PR (CI not shown for drafts)
- `(CI ✓)` / `(CI ✗)` / `(CI ⏳)` — CI status when no PR exists
- `⚠ N behind` — branch is N commits behind main (may need rebase)

Status hierarchy: orphan > merged > PR/CI > CI > behind (only highest priority shown).

PR and CI status load asynchronously via `gh` CLI — the picker opens instantly and indicators appear after ~500ms.

## Session Management with sesh

Worktrees integrate with [sesh](https://github.com/joshmedeski/sesh), a tmux session manager. Sessions are discovered dynamically via [zoxide](https://github.com/ajeetdsouza/zoxide) — no manual session configuration is needed.

When you run `wt <branch>`, a new tmux session is created via `sesh connect`, named after the worktree path. Sesh uses zoxide's frecency database to sort and discover sessions, so frequently accessed worktrees appear first in the picker (`Ctrl-a T`).

Configuration is in `~/.config/sesh/sesh.toml` (minimal by design — zoxide handles discovery).

## Auto-installation of Dependencies

When creating a new worktree, dependencies are automatically installed in the new sesh session:

1. `wt` (or the `Ctrl-a W` picker) creates the worktree with `wt-create` and, when it is new, a `.wt-new` marker file
2. `sesh connect` opens a new tmux session
3. The shell starts and `load-nvmrc` (defined in `~/.zshrc`) activates the Node version of `.nvmrc`, falling back to `nvm use default` if that version is not installed
4. `~/.aliases` detects the `.wt-new` marker, removes it and runs `wt-setup --no-submodules --no-envrc`, which installs dependencies based on the lockfile:
   - `package-lock.json` → `npm install`
   - `yarn.lock` → `yarn install`
   - `pnpm-lock.yaml` → `pnpm install`
   - `bun.lockb` or `bun.lock` → `bun install`

To skip auto-installation, use `wt --no-install <branch>`.

**Note**: Dependencies are only installed on worktree creation, not when reopening an existing worktree.

## Auto-loading Environment

When creating a new worktree, if the main repository has a `.envrc` file, a new `.envrc` is automatically created in the worktree that sources the main repo's environment:

1. `wt-create` (through `wt-setup`) detects if `.envrc` exists in the main worktree
2. Creates a `.envrc` in the new worktree with `source_env_if_exists`
3. Runs `direnv allow` automatically

This ensures environment variables (API keys, paths, etc.) are shared across all worktrees without manual setup.

To skip auto-creating the `.envrc`, use `wt --no-envrc <branch>`.

**Note**: The `.envrc` only sources from the main worktree, not copies. Changes to the main `.envrc` are automatically reflected in all worktrees.

### Ignored `.env` files

Files that git ignores are not in a new worktree. Apps that read a `.env` themselves (dotenv)
would start without their configuration, so every ignored `.env` or `.env.*` file of the main
worktree is **copied** to the same path in the new worktree. Templates (`.env.example`,
`.env.dist`, `.env.sample`, `.env.template`) are skipped, and so is anything inside an ignored
directory such as `node_modules`.

These are copies, not links: a worktree can change its `.env` without touching the main one or
the other worktrees, and a later change to the main `.env` is not propagated. A file already in
the worktree is never overwritten. `--no-envrc` does not skip the copy.

### Overriding Variables

To customize environment variables for a specific worktree, create a `.envrc.override` file:

```bash
# .envrc.override - worktree-specific overrides
export API_URL="http://localhost:3001"
export DEBUG=true
```

Variables in `.envrc.override` take precedence over those from the main `.envrc`.

## Submodules

`git worktree add` leaves submodule directories empty, and `git submodule update --init` in the
new worktree would clone each submodule again. Instead, `wt-create` checks out every submodule
initialized in the main worktree as a **worktree of that clone**, at the commit recorded by the
new worktree:

- nothing is cloned: objects, fetches and branches are shared with the main worktree;
- if the main worktree's clone lacks the recorded commit, it is fetched (with `--depth 1` when
  that clone is shallow, so a shallow clone stays shallow and a full one stays full);
- a submodule not initialized in the main worktree stays empty;
- a branch created in a linked submodule lives in the main worktree's clone, so it survives `wtd`.

`wt-remove` then prunes the worktree entries left in the main worktree's submodule clones.

Checking out large submodules takes minutes, so `wt` (and the tmux picker) passes
`--background-submodules`: the session opens as soon as the worktree exists, the submodules fill
in behind it, and a tmux message says when they are done. Errors go to `wt-submodules.log` in the
worktree's git dir. The Claude Code hook links them before returning.

The linking itself is `wt-link-submodules [<worktree>]`, which `wt-create` and `wt-setup` call.
Submodules already filled are skipped, so it can run again safely.

Two limits:

- Git refuses to check out the same branch twice: keep the main worktree's submodules detached
  (what `git submodule update` does) to use their branches in other worktrees.
- Nested submodules (a submodule's own submodules) are not linked.

Use `wt --no-submodules <branch>` to keep the directories empty.

## Worktrees created by other tools (`wt-setup`)

`wt-setup [--no-submodules] [--no-envrc] [--no-install] [<worktree>]` prepares a linked worktree
that something else created, the way `wt` does:

1. links the submodules (`wt-link-submodules`);
2. writes the `.envrc` that sources the main worktree's one, and allows it;
3. copies the ignored `.env` files;
4. installs dependencies from the lockfile (npm, yarn, pnpm or bun), with the Node version of
   `.nvmrc` when nvm has it.

Each step is skipped when already done, so it can run again. It does nothing in the main worktree.
A failed install makes it exit non-zero; a submodule or `direnv allow` failure is only a warning.
`wt-create` runs it with `--no-submodules --no-install` (it links submodules itself, possibly in
the background, and `wt` installs dependencies in the new session).

In Orca, set the same setup script on every project, in the project settings:

```bash
"$HOME/.local/bin/wt-setup"
```

It replaces a per-project `pnpm install` or `wt-link-submodules`. Keep it in the local settings
rather than in a repository's `orca.yaml`, which is shared with everyone who works on it.

## Claude Code Integration

Claude Code creates a worktree for `claude --worktree <name>`, the `EnterWorktree` tool and
subagents with `isolation: "worktree"`. The `WorktreeCreate` and `WorktreeRemove` hooks of
`~/.claude/settings.json` (`scripts/hook.sh`) decide how, by repository.

### Repositories Orca manages

When a running Orca knows the repository (`orca repo show`), the worktree is an Orca
workspace, so it shows in Orca's sidebar:

```bash
orca worktree create --repo "path:<main worktree>" --name fix-x --branch fix/x --no-parent
```

- The name Claude passes is the branch (`fix/x`); the workspace is named after it (`fix-x`).
- Orca branches from the repository's base ref and runs its setup script (`wt-setup`, see
  above) on its own, so submodules and `.envrc` arrive a moment after the path is returned.
- Removal runs `orca worktree rm --force` (git refuses a worktree holding submodules without
  it), then deletes the branch only if merged, like `wt-remove`.
- If Orca fails, the hook falls back to `wt-create` / `wt-remove` below.

The main checkout of such a repository stays on its default branch: questions are asked
there, work happens in a worktree. The `PreToolUse` hook denies, in the main checkout and
its submodules, Edit / Write / NotebookEdit and the git commands that move it or record work
on it (`switch`/`checkout` to another branch, branch creation or rename, `commit`, `merge`,
`rebase`, `cherry-pick`, `reset`, `stash`, `revert`, `am`, `worktree add`). Claude is told to
call `EnterWorktree` with a `feature/…` or `fix/…` name. Shell writes (`sed -i`, `>`) are
not caught.

### Other repositories

The hook calls `wt-create --cwd "${cwd}" "${name}"`, with no restrictive flags:

- Branch is auto-created if it doesn't exist (no `--no-create`)
- `.envrc` is auto-generated from the main worktree (no `--no-envrc`)
- Ignored `.env` files are copied from the main worktree

Unlike the shell `wt` function, there is no tmux session and no dependency installation. The
worktree path is returned via stdout for Claude Code to use as its working directory.

On removal it calls `wt-remove --force "${worktree_path}"`, which force-deletes the worktree
and deletes the local branch only if it is merged (`git branch -d`). Errors are silently ignored to avoid blocking Claude Code cleanup.

## Tips

- **Tab completion**: `wt` and `wtd` support zsh tab completion for branch names
- **Zoxide integration**: Worktree paths are added to zoxide for quick access with `z`
- **Full cleanup**: `wtd` deletes the worktree, tmux session, and local branch when merged (use `--keep-branch` to preserve the branch; an unmerged branch is always kept, delete it with `git branch -D`). "Merged" is `git branch -d`'s check: merged into the branch's upstream when it has one, otherwise into the repository's `HEAD` (the main checkout's branch), not necessarily `main`
- **Branch naming**: Use `feature/`, `hotfix/`, `bugfix/` prefixes for clarity
- **Main repo**: Keep `main` branch in the original repo, worktrees for feature branches
- **Idempotent**: Running `wt <branch>` on an existing worktree simply opens it in sesh
- **Node version**: If `.nvmrc` exists, the correct Node version is activated before installing deps

## Troubleshooting

### "Not in a git repo"

Make sure you're inside a git repository when running worktree commands.

### "Branch not found"

The branch doesn't exist locally or on origin and you used `--no-create`. Remove the flag to create the branch automatically.

### "... exists but is not a worktree of ..." / "... is the worktree of ..."

`wt-create` (so `wt` and the picker) reuses `<repo>.wt/<name>` only when it is a registered worktree of this repository on the requested branch. A leftover folder, or another branch with the same sanitized name (`feature/a` and `feature-a`), is refused: move or remove the folder, or pick another name.

### "Uncommitted changes in ..."

`wtd` (and `wt-remove` without `--force`) refuses to delete a worktree with modified or untracked
files, including inside its submodules, and lists them. Commit or stash them, or use `wtd -f`.

### "Can't remove while inside"

You need to switch to another session before deleting the worktree with `wtd`.

### Worktree picker empty in tmux

Make sure you're in a git repository when pressing `Ctrl-a W`.
