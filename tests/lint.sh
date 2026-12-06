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
# A profile is veberarnaud, emmett, dmc or all. Without files, a check runs
# on every file of the repository. chezmoi always renders from the source of
# the repository this script lives in (a worktree included), with mock data
# and a throwaway config, state and destination: the user's chezmoi config
# and state are never read. CI=1 makes .chezmoiignore skip the files rendered
# from 1Password.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${ROOT}/home"
PROFILES=(veberarnaud emmett dmc)

# Mock data: the veberarnaud profile, which the other profiles override.
BASE_DATA='[data]
  is_mac = true
  is_linux = false
  is_windows = false
  is_unix = true
  is_apple_silicon = true
  user_dmc = false
  user_emmett = false
  user_veberarnaud = true
  project_personal = true
  project_dmc = false
  project_emmett = false
  project_vbr_tech = false
  project_eurosport = false
  project_mega_lap = false
  has_elgato = false
  has_insta360 = false
  has_scanner = false
  has_ssh_key = false
  with_android = true
  with_aws = true
  with_consul = false
  with_docker = true
  with_javascript = true
  with_nomad = false
  with_packer = false
  with_terraform = true
  with_rust = true
  with_swift = true'

# Overrides of each profile, after the hosts of home/.chezmoi.toml.tmpl.
profile_data() {
    case "$1" in
        veberarnaud) echo '{}' ;;
        emmett) echo '{"user_veberarnaud":false,"user_emmett":true,"has_ssh_key":true,"project_personal":false,"project_dmc":true,"project_emmett":true,"project_eurosport":true,"project_mega_lap":true}' ;;
        dmc) echo '{"user_veberarnaud":false,"user_dmc":true,"has_ssh_key":true,"project_dmc":true,"project_emmett":true,"project_eurosport":true,"project_mega_lap":true,"project_vbr_tech":true,"with_consul":true,"with_nomad":true,"with_packer":true}' ;;
        *)
            echo "Unknown profile: $1 (expected ${PROFILES[*]} or all)" >&2
            return 1
            ;;
    esac
}

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
printf '%s\n' "${BASE_DATA}" '[warnings]' '  configFileTemplateHasChanged = false' > "${WORK}/chezmoi.toml"
# Any 1Password call left after .chezmoiignore fails at once instead of
# prompting for a sign-in
mkdir -p "${WORK}/bin"
printf '%s\n' '#!/bin/sh' 'echo "op is disabled in tests/lint.sh: ignore this file in CI (.chezmoiignore)" >&2' 'exit 1' > "${WORK}/bin/op"
chmod +x "${WORK}/bin/op"

# chezmoi on this repository's source with the mock data of a profile.
chezmoi_ci() {
    local profile="$1"
    shift
    CI=1 PATH="${WORK}/bin:${PATH}" chezmoi \
        --config "${WORK}/chezmoi.toml" \
        --source "${SOURCE}" \
        --destination "${WORK}/home-${profile}" \
        --persistent-state "${WORK}/state-${profile}.boltdb" \
        --cache "${WORK}/cache" \
        --no-pager \
        --override-data "$(profile_data "${profile}")" \
        "$@"
}

expand_profiles() {
    if [[ "$1" == all ]]; then
        printf '%s\n' "${PROFILES[@]}"
    else
        profile_data "$1" > /dev/null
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

main() {
    local check="${1:-}"
    [[ $# -gt 0 ]] && shift
    case "${check}" in
        templates) check_templates "${1:?profile required}" ;;
        shell) check_shell "${1:?profile required}" "${@:2}" ;;
        vim) check_vim "${1:?profile required}" ;;
        toml) check_toml "$@" ;;
        yaml) check_yaml "$@" ;;
        *)
            sed -n '5,11p' "${BASH_SOURCE[0]}" >&2
            return 1
            ;;
    esac
}

main "$@"
