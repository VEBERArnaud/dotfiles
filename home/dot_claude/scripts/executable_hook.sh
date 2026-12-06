#!/bin/bash
set -euo pipefail

# Unified hook dispatcher for Claude Code

#######################################
# Parse JSON input
#######################################

if [[ -t 0 ]]; then
    input="{}"
else
    input=$(cat)
fi

# One jq call for every field a handler reads; @sh quotes each value, and
# every value is coerced to a string (null: empty, other types: their JSON);
# tool_input is read as an object ({} when it is anything else).
# Invalid input (truncated JSON, not an object) is reported on stderr and the
# hook exits 0 without a decision: a parsing error must not block the session.
hook_event="" hook_cwd="" tool_name="" tool_command="" tool_file_path=""
worktree_name="" worktree_path=""
if ! fields=$(jq -r 'def s: if . == null then "" elif type == "string" then . else tojson end;
    if type != "object" then error("hook input is not a JSON object") else . end
    | ((.tool_input | objects) // {}) as $tool
    | @sh "
hook_event=\(.hook_event_name | s)
hook_cwd=\(.cwd | s)
tool_name=\(.tool_name | s)
tool_command=\($tool.command | s)
tool_file_path=\($tool.file_path // $tool.notebook_path | s)
worktree_name=\(.name | s)
worktree_path=\(.worktree_path | s)
"' <<< "${input}" 2>&1) || [[ "${fields}" != *hook_event=* ]]; then
    echo "hook.sh: cannot parse the hook input, no decision taken: ${fields}" >&2
    exit 0
fi
eval "${fields}"

#######################################
# Lefthook quality gates
#
# A repository opts in by carrying a lefthook config (main or -local).
# No config, no lefthook binary or no git repository: the gate is skipped
# silently, so Claude keeps working in any repository.
#######################################

repo_root() {
    git -C "${hook_cwd:-$(pwd)}" rev-parse --show-toplevel 2>/dev/null || true
}

has_lefthook_config() {
    local root="${1}"
    local file

    command -v lefthook &> /dev/null || return 1
    for file in "${root}"/{,.}lefthook{,-local}.{yml,yaml,toml,json}; do
        [[ -f "${file}" ]] && return 0
    done
    return 1
}

# True when git itself already runs lefthook for this hook (lefthook install)
git_hook_installed() {
    local root="${1}"
    local hook="${2}"
    local hooks_dir

    hooks_dir=$(git -C "${root}" rev-parse --path-format=absolute --git-path hooks 2>/dev/null) || return 1
    [[ -f "${hooks_dir}/${hook}" ]] && grep -q lefthook "${hooks_dir}/${hook}"
}

# Uncommitted changes, or commits not pushed to the upstream branch
has_unverified_changes() {
    local root="${1}"
    local upstream

    [[ -n "$(git -C "${root}" status --porcelain 2>/dev/null)" ]] && return 0
    # No upstream yet: nothing has been pushed
    upstream=$(git -C "${root}" rev-parse --abbrev-ref '@{upstream}' 2>/dev/null) || return 0
    [[ "$(git -C "${root}" rev-list --count "${upstream}..HEAD" 2>/dev/null || echo 0)" -gt 0 ]]
}

# Every changed file, staged or not: Claude often stages and commits in the
# same command, so the index alone would miss what the commit will contain
changed_files() {
    git -C "${1}" status --porcelain --untracked-files=all 2>/dev/null \
        | awk '$1 !~ /D/ { print $NF }'
}

# --no-auto-install: the gate only needs the config, it never writes git
# hooks into the clone. Output limited to failures, it ends up in a reason.
run_lefthook_stage() {
    local root="${1}"
    local stage="${2}"
    shift 2

    (cd "${root}" && NO_COLOR=1 LEFTHOOK_OUTPUT=failure,execution_out \
        lefthook run "${stage}" --no-tty --colors off --no-auto-install "$@" 2>&1)
}

# Last 3000 characters of a command output, without ANSI escapes
tail_output() {
    printf '%s' "${1}" | sed -E "s/$(printf '\033')\[[0-9;]*m//g" | tail -c 3000
}

deny_tool_use() {
    jq -n --arg reason "${1}" '{
        hookSpecificOutput: {
            hookEventName: "PreToolUse",
            permissionDecision: "deny",
            permissionDecisionReason: $reason
        }
    }'
}

block_stop() {
    jq -n --arg reason "${1}" '{decision: "block", reason: $reason}'
}

# A DMC run worktree (<repo>.wt/dmc-<workflow>-<run>): the workflow gates on
# its own (validate, create-pr), and a blocked stop would replace the agent's
# final reply, whose STATUS line the orchestrator routes on
is_dmc_worktree() {
    [[ "$(basename "${1}")" == dmc-* && "$(dirname "${1}")" == *.wt ]]
}

#######################################
# Orca
#
# A repository registered in a running Orca gets its worktrees as Orca
# workspaces, and its main checkout stays on the default branch: questions are
# asked there, work happens in a worktree. Without Orca (headless hosts) or for
# a repository Orca does not know, nothing changes.
#######################################

# The main worktree of the repository holding a directory
main_worktree() {
    git -C "${1}" worktree list --porcelain 2>/dev/null | awk 'NR == 1 { print $2 }'
}

orca_manages_repo() {
    command -v orca &> /dev/null || return 1
    orca repo show --repo "path:${1}" --json 2>/dev/null | jq -e '.ok == true' &> /dev/null
}

orca_manages_worktree() {
    command -v orca &> /dev/null || return 1
    orca worktree show --worktree "path:${1}" --json 2>/dev/null \
        | jq -e '.ok == true and .result.worktree.isMainWorktree == false' &> /dev/null
}

# Nearest existing directory of a path (a file Write is about to create)
existing_dir() {
    local path="${1}"
    while [[ ! -d "${path}" && "${path}" != "/" ]]; do
        path=$(dirname "${path}")
    done
    echo "${path}"
}

# True when a directory sits in the main checkout of an Orca-managed
# repository, its submodules included (a linked worktree has a .git file)
in_orca_main_checkout() {
    local top super
    top=$(git -C "$(existing_dir "${1}")" rev-parse --show-toplevel 2>/dev/null) || return 1
    while super=$(git -C "${top}" rev-parse --show-superproject-working-tree 2>/dev/null) \
        && [[ -n "${super}" ]]; do
        top="${super}"
    done
    [[ -d "${top}/.git" ]] && orca_manages_repo "${top}"
}

main_checkout_reason() {
    echo "This is the main checkout of a repository Orca manages: it stays on its default branch and agents do not change it. Call EnterWorktree first with name \"feature/<topic>\" or \"fix/<topic>\" (it creates an Orca workspace on that branch), then do the work there."
}

# Reading git commands out of a shell command line.
#
# Best effort, not a shell parser: a few simple rules catch the usual ways an
# agent writes a command, and a command they miss is let through (git's own
# hooks, once lefthook is installed, remain the real gate). What must not
# happen is a denial for text that is not run, so text is dropped first:
#   - quoted strings are replaced by Q, even across lines (commit messages)
#   - heredoc bodies (<<WORD ... WORD) are dropped
#   - comments are dropped: an unquoted # at word start, to the end of line
# Commands run through bash -c '...' are not looked into.
# git's global options (-C <dir>, -c <key=val>, --git-dir=, --work-tree=) are
# skipped to find the subcommand.

# The command with its quoted strings, heredoc bodies and comments dropped
shell_commands() {
    awk '
        # Inside a heredoc body: skip up to its terminator line
        heredoc != "" {
            line = $0
            if (dash) sub(/^\t+/, "", line)
            if (line == heredoc) heredoc = ""
            next
        }
        { if (q == "") out = ""
          prev = " "
          for (i = 1; i <= length($0); i++) {
              c = substr($0, i, 1)
              if (q != "") {
                  if (c == "\\" && q == "\"") i++
                  else if (c == q) { q = ""; out = out "Q"; prev = "Q" }
                  continue
              }
              if (c == "\\") { out = out substr($0, i, 2); i++; prev = "x"; continue }
              if (c == "\"" || c == "\047") { q = c; continue }
              if (c == "#" && prev ~ /[[:space:];&|(]/) break
              if (substr($0, i, 2) == "<<" && substr($0, i + 2, 1) != "<" \
                  && match(substr($0, i), /^<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) {
                  word = substr($0, i, RLENGTH)
                  dash = (substr(word, 3, 1) == "-")
                  gsub(/^<<-?[ \t]*|["\047]/, "", word)
                  pending = word
                  i += RLENGTH - 1
                  continue
              }
              out = out c; prev = c
          }
          # A quote still open: the string goes on, on the next line
          if (q == "") print out
          if (pending != "") { heredoc = pending; pending = "" }
        }
        END { if (q != "") print out }' <<< "${1}"
}

# Skips git's global options in words[] (git at index 0): sets git_sub_index
# to the subcommand's index and git_target to the -C directory (else the hook
# cwd)
git_globals() {
    git_sub_index=1
    git_target="${hook_cwd}"
    while [[ "${words[git_sub_index]:-}" == -* ]]; do
        case "${words[git_sub_index]}" in
            -C)
                git_target="${words[git_sub_index + 1]:-}"
                [[ "${git_target}" == /* ]] || git_target="${hook_cwd}/${git_target}"
                git_sub_index=$((git_sub_index + 2)) ;;
            -c|--git-dir|--work-tree|--namespace|--exec-path)
                git_sub_index=$((git_sub_index + 2)) ;;
            *)
                # --git-dir=..., --work-tree=..., --no-pager, -P...
                git_sub_index=$((git_sub_index + 1)) ;;
        esac
    done
}

# Every git invocation of a shell command, one per line, cut at ; & | and
# line ends: git in command position (line start or after ; & | ( and env
# assignments), without what precedes it
git_invocations() {
    grep -oE '(^|[;&|(])[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*git[[:space:]][^;&|]*' <<< "${1}" \
        | sed -E 's/^[^g]*git/git/'
}

# git commands that move a checkout off its default branch or record work on
# it. Prints the directory each one targets (-C, else the hook cwd).
git_write_targets() {
    local line words target sub default git_sub_index git_target
    while IFS= read -r line; do
        read -ra words <<< "${line}"
        git_globals
        target="${git_target}"
        sub="${words[git_sub_index]:-}"
        local args=("${words[@]:git_sub_index+1}")
        case "${sub}" in
            commit|merge|rebase|cherry-pick|reset|revert|am)
                echo "${target}" ;;
            stash)
                # list and show only read the stash
                [[ "${args[0]:-}" == "list" || "${args[0]:-}" == "show" ]] || echo "${target}" ;;
            worktree)
                [[ "${args[0]:-}" == "add" ]] && echo "${target}" ;;
            branch)
                # Creating or renaming; listing and deleting are fine
                if [[ ${#args[@]} -gt 0 && "${args[0]}" != -* ]]; then
                    echo "${target}"
                elif [[ " ${args[*]:-} " =~ \ -(m|M|c|C|-move|-copy)\  ]]; then
                    echo "${target}"
                fi ;;
            switch|checkout)
                default=$(git -C "${target}" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
                [[ "${args[*]:-}" == "${default#origin/}" ]] || echo "${target}" ;;
        esac
    done < <(git_invocations "$(shell_commands "${1}")")
}

# The arguments of every git commit a shell command runs, one commit per
# line (quoted strings already blanked by shell_commands: a message mentioning
# a flag, or holding a ; or &&, is not read as part of the command)
git_commit_args() {
    local line words git_sub_index git_target
    while IFS= read -r line; do
        read -ra words <<< "${line}"
        git_globals
        [[ "${words[git_sub_index]:-}" == "commit" ]] && echo "commit ${words[*]:git_sub_index+1}"
    done < <(git_invocations "$(shell_commands "${1}")")
    return 0
}

# True when the arguments of a git commit skip its hooks: --no-verify, or -n
# alone or in a cluster of short options (-n, -nm)
commit_skips_hooks() {
    local words word opts i
    read -ra words <<< "${1}"
    for ((i = 0; i < ${#words[@]}; i++)); do
        word="${words[i]}"
        case "${word}" in
            --no-verify) return 0 ;;
            --) return 1 ;;
            --message|--file|--author|--date|--template|--reuse-message|--reedit-message|--fixup|--squash|--cleanup|--trailer)
                i=$((i + 1)) ;;
            --*) ;;
            -*)
                # Short options up to the first one taking a value (-m, -F,
                # -c, -C, -t); the value follows it, or is the next word
                opts="${word#-}"
                [[ "${opts%%[mFcCt]*}" == *n* ]] && return 0
                [[ "${opts}" =~ [mFcCt]$ ]] && i=$((i + 1)) ;;
        esac
    done
    return 1
}

# Deny, in an Orca main checkout, file edits and git writes
guard_main_checkout() {
    local target file_path
    case "${tool_name}" in
        Bash)
            while IFS= read -r target; do
                if in_orca_main_checkout "${target}"; then
                    deny_tool_use "$(main_checkout_reason)"
                    return 1
                fi
            done < <(git_write_targets "${tool_command}")
            ;;
        Edit|Write|NotebookEdit)
            file_path="${tool_file_path}"
            [[ -n "${file_path}" ]] || return 0
            [[ "${file_path}" == /* ]] || file_path="${hook_cwd}/${file_path}"
            if in_orca_main_checkout "$(dirname "${file_path}")"; then
                deny_tool_use "$(main_checkout_reason)"
                return 1
            fi
            ;;
    esac
    return 0
}

#######################################
# Hook handlers
#######################################

handle_stop() {
    local root output

    root=$(repo_root)
    if [[ -n "${root}" ]] && ! is_dmc_worktree "${root}" \
        && has_lefthook_config "${root}" && has_unverified_changes "${root}"; then
        # --force: run even when nothing is pending for push
        if ! output=$(run_lefthook_stage "${root}" pre-push --force); then
            # Only the last reply reaches an orchestrator: it must carry the
            # original conclusion, not just the fix
            block_stop "pre-push checks failed, fix them before finishing, then restate your complete final reply:
$(tail_output "${output}")"
        fi
    fi
}

handle_pre_tool_use() {
    local root output file commits args

    guard_main_checkout || return 0
    [[ "${tool_name}" == "Bash" ]] || return 0

    # Only the arguments of the git commit invocations are inspected: another
    # command of the line (git log -n 1) or a commit message mentioning the
    # flag must not trigger a denial
    commits=$(git_commit_args "${tool_command}")
    [[ -n "${commits}" ]] || return 0
    while IFS= read -r args; do
        if commit_skips_hooks "${args#commit}"; then
            deny_tool_use "Commit with --no-verify is not allowed: the pre-commit checks must run"
            return 0
        fi
    done <<< "${commits}"

    root=$(repo_root)
    [[ -n "${root}" ]] || return 0
    has_lefthook_config "${root}" || return 0
    # Installed git hook: git runs pre-commit itself, no need to run it twice
    git_hook_installed "${root}" pre-commit && return 0

    local files=()
    while IFS= read -r file; do
        [[ -n "${file}" ]] && files+=(--file "${file}")
    done < <(changed_files "${root}")
    [[ ${#files[@]} -gt 0 ]] || return 0

    if ! output=$(run_lefthook_stage "${root}" pre-commit "${files[@]}"); then
        deny_tool_use "pre-commit checks failed, fix them before committing:
$(tail_output "${output}")"
    fi
}

handle_worktree_create() {
    local name="${worktree_name}" cwd="${hook_cwd}"

    [[ -z "${name}" ]] && { echo "Missing name" >&2; exit 1; }

    # Orca: a workspace named after the branch (fix/x → fix-x), from the
    # repository's base ref; Orca runs its setup script (wt-setup) on its own
    local root path
    root=$(main_worktree "${cwd}")
    if [[ -n "${root}" ]] && orca_manages_repo "${root}"; then
        if path=$(orca worktree create --repo "path:${root}" --name "${name//\//-}" \
            --branch "${name}" --no-parent --json 2>/dev/null | jq -er '.result.worktree.path'); then
            echo "${path}"
            return 0
        fi
        echo "orca worktree create failed, falling back to wt-create" >&2
    fi

    # Delegate to standalone script
    # stdout passthrough: wt-create prints the path, hook forwards it to Claude
    wt-create --cwd "${cwd}" "${name}"
}

handle_worktree_remove() {
    local branch root

    [[ -z "${worktree_path}" ]] && return 0

    if orca_manages_worktree "${worktree_path}"; then
        branch=$(git -C "${worktree_path}" branch --show-current 2>/dev/null || true)
        root=$(main_worktree "${worktree_path}")
        # --force: git refuses a worktree holding submodules without it
        if orca worktree rm --worktree "path:${worktree_path}" --force --json 2>/dev/null \
            | jq -e '.ok == true' &> /dev/null; then
            # Like wt-remove: the branch goes only once merged
            if [[ -n "${branch}" && -n "${root}" ]]; then
                git -C "${root}" branch -d "${branch}" &> /dev/null || true
            fi
            return 0
        fi
    fi

    # Delegate to standalone script (tolerant to failures)
    wt-remove --force "${worktree_path}" 2>/dev/null || true
}

#######################################
# Main routing
#######################################

case "${hook_event}" in
    "Stop")              handle_stop ;;
    "PreToolUse")        handle_pre_tool_use ;;
    "WorktreeCreate")    handle_worktree_create ;;
    "WorktreeRemove")    handle_worktree_remove ;;
    *) ;;
esac

exit 0
