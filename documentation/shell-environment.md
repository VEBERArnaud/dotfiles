# Shell Environment

The shell environment is split into two drop-in directories sourced automatically by zsh. This avoids a monolithic `.zprofile` or `.zshenv` and makes it easy to add, remove, or conditionally include configuration.

## Components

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

## Architecture

### `~/.zprofile.d/` — Login Shell

Sourced by `~/.zprofile` via a `*.sh(N)` glob. These files run once per login session (terminal window, SSH session). Use this for environment variables and PATH modifications. `~/.zshenv` also sources `~/.zprofile` for a first-level shell that is not a login shell (`SHLVL` 1), so scripts get the same environment.

Nested shells inherit the exported variables but not shell functions or hooks: anything that defines a hook (direnv, zoxide, the nvm `chpwd` hook) belongs in `~/.zshrc`, not here.

### `~/.zshenv.d/` — Every Shell

Sourced by `~/.zshenv` via a `*.sh(N)` glob. These files run for every shell invocation (including non-interactive scripts). Use this for variables that must be available everywhere, such as API tokens injected from 1Password at `chezmoi apply` time.

### Sourcing Mechanism

Both directories use the same pattern:

```zsh
if [[ -d "${ZDOTDIR:-$HOME}/.zprofile.d" ]]; then
  for file in "${ZDOTDIR:-$HOME}/.zprofile.d"/*.sh(N); do
    source "$file"
  done
fi
```

The `(N)` glob qualifier ensures no error if the directory is empty. Files are sourced in alphabetical order, so numeric prefixes control load order.

### `~/.zshrc` — Interactive Shells

Loads Prezto (`~/.zpreztorc`), then sets the history size (`HISTSIZE` and `SAVEHIST` at 32768, after the Prezto history module set its own default), the Starship prompt, the direnv hook, zoxide (`z`), the nvm `.nvmrc` auto-switch hook (`load-nvmrc` on `chpwd`, with `.with_javascript`; it loads `nvm.sh` itself when the shell did not inherit the `nvm` function), the tmux autostart inside Ghostty, then `~/.aliases` and `~/.extra`.

## Numbering Convention

| Range   | Category           | Description                                    |
| ------- | ------------------ | ---------------------------------------------- |
| `00-09` | Base environment   | Locale, editor, PATH, pager, terminal          |
| `10-19` | Package managers   | Homebrew                                       |
| `20-29` | Languages/runtimes | dotenv, Node.js/nvm, Rust, Docker, Android     |
| `30-39` | Databases/services | (none today)                                   |
| `40-49` | Shell tools        | fzf, tokens of CLI tools                       |
| `50-79` | (reserved)         | Available for future use                       |
| `80-89` | Cleanup/system     | Temp directory setup                           |
| `90-99` | Local overrides    | Source `~/.zshenv.local`                       |

## Files in `~/.zprofile.d/`

| File                    | Template | Guard                                  | Description                                                |
| ----------------------- | -------- | -------------------------------------- | ---------------------------------------------------------- |
| `00-locale.sh`          | No       | —                                      | Sets `LANG` and `LC_ALL` to `en_US.UTF-8`                  |
| `01-editor.sh`          | No       | —                                      | Sets `EDITOR` and `VISUAL` to `vim`                        |
| `02-path.sh`            | No       | —                                      | Adds `~/.local/bin` to PATH                                |
| `04-pager.sh`           | No       | —                                      | Configures `less` as pager with sensible defaults          |
| `05-terminal.sh`        | No       | —                                      | Sets the key sequence timeout (`KEYTIMEOUT`)               |
| `10-homebrew.sh.tmpl`   | Yes      | brew path exists                       | Initializes Homebrew shellenv, disables analytics          |
| `21-javascript.sh.tmpl` | Yes      | `.with_javascript`                     | Sets `NVM_DIR` and loads nvm (hook in `~/.zshrc`)          |
| `22-rust.sh.tmpl`       | Yes      | `.with_rust`                           | Adds Homebrew's rustup `bin` to PATH                       |
| `23-docker.sh.tmpl`     | Yes      | `.with_docker`                         | Adds Docker Desktop's `~/.docker/bin` to PATH              |
| `24-android.sh.tmpl`    | Yes      | `.with_android`                        | Sets `ANDROID_HOME`, PATH; guarded `JAVA_HOME` (JDK 21)    |
| `41-fzf.sh`             | No       | —                                      | Sets fzf default command to `rg --files --hidden`          |
| `80-tmpdir.sh`          | No       | —                                      | Ensures `$TMPDIR` exists with 700 permissions              |
| `99-local.sh`           | No       | —                                      | Sources `~/.zshenv.local` if it exists (login shells only) |

## Files in `~/.zshenv.d/`

These files set environment variables that must be available in all shells, including non-interactive ones. They typically contain secrets injected from 1Password at `chezmoi apply` time. They follow the same numbering convention as `zprofile.d/`.

| File                                | Template | Guard                                      | Description                                     |
| ----------------------------------- | -------- | ------------------------------------------ | ----------------------------------------------- |
| `20-dotenv.sh.tmpl`                 | Yes      | `.with_javascript`                         | Silences dotenv v17+ tips (`DOTENV_CONFIG_QUIET`) |
| `private_40-eurosport-jira.sh.tmpl` | Yes      | `.project_eurosport` (`.chezmoiignore`), not in CI | Sets `JIRA_API_TOKEN` from 1Password (mode 600) |
| `private_41-things3.sh.tmpl`        | Yes      | not in CI (`.chezmoiignore`)               | Sets `THINGS_AUTH_TOKEN` from 1Password (mode 600) |

Files holding a token take the `private_` prefix, so chezmoi deploys them with mode 600.

## Template Guards

Template files (`.tmpl`) use chezmoi's Go template conditionals to produce an empty file when the guard is false. This means the file still exists but is empty and has no effect when sourced.

Example pattern:

```go
{{- if .with_rust }}
# Rust
export PATH="${HOMEBREW_PREFIX}/opt/rustup/bin:$PATH"
{{- end }}
```

If `.with_rust` is `false`, the rendered file is empty.

## Adding a New Drop-in File

1. Choose the appropriate directory (`zprofile.d` for login shell, `zshenv.d` for all shells)
2. Pick a numeric prefix in the correct range for the category
3. Create the file in `home/dot_zprofile.d/` or `home/dot_zshenv.d/`
4. Add `.tmpl` suffix if the file needs template variables
5. Wrap content in a guard if it should be conditional: `{{- if .with_feature }}...{{- end }}`
6. Run `chezmoi apply` to deploy

When a drop-in is renamed or removed, add its old target path to `home/.chezmoiremove`: chezmoi does not delete it, and the glob would keep sourcing it.
