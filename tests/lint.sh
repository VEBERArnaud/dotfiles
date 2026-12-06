#!/usr/bin/env bash
# Quality checks shared by CI (.github/workflows/lint.yml) and lefthook
# (lefthook.yml), so both run the same commands on the same files.
#
# Usage: tests/lint.sh <check> [profile] [file...]
#   templates <profile>          render every template (chezmoi diff)
#   shell     <profile> [file...] shellcheck sh/bash scripts, zsh -n zsh files
#   vim       <profile>          vint on the rendered vimrc
#   toml      [file...]          taplo lint
#   yaml      [file...]          yamllint (relaxed)
#
# A profile is veberarnaud, emmett, dmc or all: the data of a profile is
# home/.chezmoi.toml.tmpl rendered for the real hostname of that machine
# (macOS, Apple Silicon), so a syntax error in it fails every check and the
# flags always match the real hosts. Without files, a check runs on every
# file of the repository. chezmoi always renders from the source of the
# repository this script lives in (a worktree included), with a throwaway
# config, state and destination: the user's chezmoi config and state are
# never read. CI=1 makes .chezmoiignore skip the files rendered from
# 1Password, and an op stub fails any 1Password call left.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${ROOT}/home"
PROFILES=(veberarnaud emmett dmc)

# Hostname of the machine each profile stands for (home/.chezmoi.toml.tmpl)
profile_hostname() {
    case "$1" in
        veberarnaud) echo VEBERArnaud-MacBookPro2023 ;;
        emmett) echo VEBERArnaud-MacMini2023 ;;
        dmc) echo VEBERArnaud-MacMini2026 ;;
        *) return 1 ;;
    esac
}

profile_machine() {
    printf '{"chezmoi":{"hostname":"%s","os":"darwin","arch":"arm64"}}' "$(profile_hostname "$1")"
}

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
# Any 1Password call left after .chezmoiignore fails at once instead of
# prompting for a sign-in
mkdir -p "${WORK}/bin"
printf '%s\n' '#!/bin/sh' 'echo "op is disabled in tests/lint.sh: ignore this file in CI (.chezmoiignore)" >&2' 'exit 1' > "${WORK}/bin/op"
chmod +x "${WORK}/bin/op"
: > "${WORK}/empty.toml"

# The config of a profile: home/.chezmoi.toml.tmpl rendered as chezmoi init
# would on that machine.
render_config() {
    local profile="$1" config="${WORK}/chezmoi-$1.toml"
    echo "Rendering home/.chezmoi.toml.tmpl (${profile})"
    CI=1 PATH="${WORK}/bin:${PATH}" chezmoi \
        --config "${WORK}/empty.toml" \
        --source "${SOURCE}" \
        --override-data "$(profile_machine "${profile}")" \
        execute-template --init < "${SOURCE}/.chezmoi.toml.tmpl" > "${config}"
    printf '%s\n' '[warnings]' '  configFileTemplateHasChanged = false' >> "${config}"
}

# chezmoi on this repository's source with the config of a profile.
chezmoi_ci() {
    local profile="$1"
    shift
    CI=1 PATH="${WORK}/bin:${PATH}" chezmoi \
        --config "${WORK}/chezmoi-${profile}.toml" \
        --source "${SOURCE}" \
        --destination "${WORK}/home-${profile}" \
        --persistent-state "${WORK}/state-${profile}.boltdb" \
        --cache "${WORK}/cache" \
        --no-pager \
        --override-data "$(profile_machine "${profile}")" \
        "$@"
}

# Profile names are validated by main before any expansion
expand_profiles() {
    if [[ "$1" == all ]]; then
        printf '%s\n' "${PROFILES[@]}"
    else
        printf '%s\n' "$1"
    fi
}

# Shell language of a file from its first line, or from its path for the zsh
# startup files that have no shebang (home/dot_z*, the .d folders included):
# sh, zsh or nothing.
shell_of() {
    local file="$1" first="$2"
    case "${first}" in
        '#!'*zsh*) echo zsh; return ;;
        '#!'*sh*) echo sh; return ;;
        '#!'*) return ;;
    esac
    case "${file}" in
        home/dot_z*) echo zsh ;;
    esac
}

# Files that may hold shell code: a shebang naming a shell, or a zsh path.
is_shell_candidate() {
    local file="$1"
    [[ -f "${ROOT}/${file}" ]] || return 1
    case "${file}" in
        home/dot_z*) return 0 ;;
    esac
    grep -qE '^#!.*(ba|z)?sh' "${ROOT}/${file}"
}

lint_shell_file() {
    local profile="$1" file="$2" rendered="${WORK}/rendered" lang
    if [[ "${file}" == *.tmpl ]]; then
        # Rendered from 1Password: skipped in CI by .chezmoiignore too
        if grep -q 'onepassword' "${ROOT}/${file}"; then
            echo "skip ${file} (1Password)"
            return 0
        fi
        chezmoi_ci "${profile}" execute-template < "${ROOT}/${file}" > "${rendered}" || return 1
    else
        cp -f "${ROOT}/${file}" "${rendered}"
    fi
    [[ -s "${rendered}" ]] || return 0 # template guarded off for this profile
    lang="$(shell_of "${file}" "$(head -n 1 "${rendered}")")"
    case "${lang}" in
        sh)
            echo "shellcheck ${file}"
            shellcheck -s bash -e SC1091 - < "${rendered}"
            ;;
        zsh)
            echo "zsh -n ${file}"
            zsh -n "${rendered}"
            ;;
    esac
}

check_templates() {
    local profile
    for profile in $(expand_profiles "$1"); do
        echo "Rendering every template (${profile})"
        chezmoi_ci "${profile}" diff --exclude externals > /dev/null
    done
}

check_shell() {
    local profiles="$1" profile file first=1 rc=0 candidates=()
    shift
    while IFS= read -r file; do
        is_shell_candidate "${file}" && candidates+=("${file}")
    done < <(if [[ $# -eq 0 ]]; then git -C "${ROOT}" ls-files; else printf '%s\n' "$@"; fi)
    [[ ${#candidates[@]} -gt 0 ]] || return 0
    for profile in $(expand_profiles "${profiles}"); do
        echo "Shell files (${profile})"
        for file in "${candidates[@]}"; do
            # Plain files do not depend on the profile: check them once
            [[ "${file}" == *.tmpl || ${first} -eq 1 ]] || continue
            lint_shell_file "${profile}" "${file}" || rc=1
        done
        first=0
    done
    return "${rc}"
}

check_vim() {
    local profile
    for profile in $(expand_profiles "$1"); do
        echo "vint dot_vimrc.tmpl (${profile})"
        chezmoi_ci "${profile}" execute-template < "${SOURCE}/dot_vimrc.tmpl" > "${WORK}/vimrc"
        vint "${WORK}/vimrc"
    done
}

check_toml() {
    local file files=("$@")
    if [[ $# -eq 0 ]]; then
        # modify_* are chezmoi modify scripts, not TOML content
        while IFS= read -r file; do
            files+=("${file}")
        done < <(git -C "${ROOT}" ls-files '*.toml' | grep -v '/modify_')
    fi
    (cd "${ROOT}" && taplo lint "${files[@]}")
}

check_yaml() {
    if [[ $# -eq 0 ]]; then
        set -- .
    fi
    (cd "${ROOT}" && yamllint -d relaxed "$@")
}

usage() {
    sed -n '5,11p' "${BASH_SOURCE[0]}" >&2
    return 1
}

main() {
    local check="${1:-}" profile
    [[ $# -gt 0 ]] && shift
    case "${check}" in
        templates|shell|vim)
            if [[ "${1:-}" != all ]] && ! profile_hostname "${1:-}" > /dev/null; then
                echo "Unknown profile: '${1:-}' (expected ${PROFILES[*]} or all)" >&2
                return 1
            fi
            for profile in $(expand_profiles "$1"); do
                render_config "${profile}"
            done
            ;;
        toml|yaml) ;;
        *) usage ;;
    esac
    case "${check}" in
        templates) check_templates "$1" ;;
        shell) check_shell "$1" "${@:2}" ;;
        vim) check_vim "$1" ;;
        toml) check_toml "$@" ;;
        yaml) check_yaml "$@" ;;
    esac
}

main "$@"
