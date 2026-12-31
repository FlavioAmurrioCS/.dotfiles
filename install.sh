#!/usr/bin/env bash
set -euo pipefail

DOTFILES="${DOTFILES:-${HOME}/.dotfiles}"
REPO_URL="${REPO_URL:-https://github.com/FlavioAmurrioCS/.dotfiles.git}"
BACKUP=0
BACKUP_DIR="${HOME}/.dotfiles-backup/$(date +%Y-%m-%d-%H%M%S)"
# Written once `mise run stubs` has run. After that, a stub that differs from
# its template holds this machine's edits, so --backup leaves it alone.
STUBS_MARKER="${HOME}/.local/state/dotfiles/stubs-installed"

for arg in "$@"; do
    case "${arg}" in
        --backup) BACKUP=1 ;;
        *)
            echo "usage: install.sh [--backup]" >&2
            exit 2
            ;;
    esac
done

# Move a path under ~ into the backup folder, at the same path relative to ~.
backup() {
    local rel="${1#"${HOME}"/}"
    mkdir -p "$(dirname "${BACKUP_DIR}/${rel}")"
    mv "$1" "${BACKUP_DIR}/${rel}"
    echo "moved ~/${rel} to ${BACKUP_DIR}/${rel}"
}

# mise refuses to replace real files and folders, but replaces wrong symlinks.
backup_dotfiles() {
    local mode target source rel
    # A jq on PATH may be a mise shim with no version set, so always pin one.
    mise dot status --json |
        mise x jq@1.8.2 -- jq -r '.files[] | select(.state == "differs")
            | [.mode, (.target | sub("^~/"; env.HOME + "/")), .origin.source] | @tsv' |
        while IFS=$'\t' read -r mode target source; do
            case "${mode}" in
                symlink)
                    if [[ -e "${target}" && ! -L "${target}" ]]; then backup "${target}"; fi
                    ;;
                symlink-each)
                    (cd "${source}" && find . \( -type f -o -type l \)) | while read -r rel; do
                        rel="${rel#./}"
                        if [[ -e "${target}/${rel}" && ! -L "${target}/${rel}" ]]; then backup "${target}/${rel}"; fi
                    done
                    ;;
            esac
        done
}

# Stubs are edited per machine, so only move ones that differ from the template.
backup_stubs() {
    local f
    (cd "${DOTFILES}/stubs" && find . -type f) | while read -r f; do
        f="${f#./}"
        if [[ -e "${HOME}/${f}" || -L "${HOME}/${f}" ]] && ! cmp -s "${DOTFILES}/stubs/${f}" "${HOME}/${f}"; then
            backup "${HOME}/${f}"
        fi
    done
}

# Print a git key from the machine's own config: ~/.config/git/config if it's
# a real file (a link is the old shared config), else the config.local it
# replaced. Prints nothing if neither has it.
machine_git() {
    local f
    for f in "${HOME}/.config/git/config" "${HOME}/.config/git/config.local"; do
        if [[ -f "${f}" && ! -L "${f}" ]] && git config --file "${f}" --get "$1"; then return; fi
    done
}

# Set a git key in the stub, unless it's empty or the stub already has one.
restore_git() {
    local stub="${HOME}/.config/git/config"
    if [[ -n "$2" ]] && ! git config --file "${stub}" --get "$1" >/dev/null; then
        git config --file "${stub}" "$1" "$2"
        echo "kept $1 in ~/.config/git/config"
    fi
}

# zsh skips these once ~/.zshenv sets ZDOTDIR.
backup_shadowing() {
    local f
    for f in .zshrc .zprofile .zlogin .zlogout; do
        if [[ -e "${HOME}/${f}" || -L "${HOME}/${f}" ]]; then backup "${HOME}/${f}"; fi
    done
}

if ! command -v mise >/dev/null 2>&1; then
    curl -fsSL https://mise.run | sh
    export PATH="${HOME}/.local/bin:${PATH}"
fi

# Run from a clone, use that clone. Piped (curl | bash), clone to DOTFILES.
script="${BASH_SOURCE[0]:-}"
if [[ -f "${script}" && -e "$(dirname "${script}")/.git" ]]; then
    DOTFILES="$(cd "$(dirname "${script}")" && pwd -P)"
elif [[ ! -d "${DOTFILES}/.git" ]]; then
    git clone "${REPO_URL}" "${DOTFILES}"
fi

# Every link and setting uses ~/.dotfiles, so point it at the clone.
if [[ ! -e "${HOME}/.dotfiles" && ! -L "${HOME}/.dotfiles" ]]; then
    ln -s "${DOTFILES}" "${HOME}/.dotfiles"
elif [[ "$(cd "${HOME}/.dotfiles" 2>/dev/null && pwd -P)" != "$(cd "${DOTFILES}" && pwd -P)" ]]; then
    echo "error: ~/.dotfiles isn't ${DOTFILES}; move it aside and run again" >&2
    exit 1
fi
DOTFILES="${HOME}/.dotfiles"

mkdir -p "${HOME}/.config/mise/conf.d"
mapping="${HOME}/.config/mise/conf.d/dotfiles.toml"
if ((BACKUP)) && [[ -e "${mapping}" && ! -L "${mapping}" ]]; then backup "${mapping}"; fi
ln -sfn "${DOTFILES}/.config/mise/conf.d/dotfiles.toml" "${mapping}"

# --backup and `mise run stubs` can replace git's config, so read the identity first.
git_name="$(machine_git user.name)"
git_email="$(machine_git user.email)"
git_signingkey="$(machine_git user.signingkey)"

mise trust "${DOTFILES}"
if ((BACKUP)); then
    backup_dotfiles
    if [[ -e "${STUBS_MARKER}" ]]; then
        echo "kept stubs: an earlier run installed them, so changes are your edits"
    else
        backup_stubs
    fi
    backup_shadowing
fi
mise dotfiles apply --yes
mise -C "${DOTFILES}" install
# Download vale packages: from ~ for the user config, from the repo for its own.
# `--if-needed` (vale 3.30+) skips a sync whose Packages haven't changed. The
# lint pin in mise.toml is older, and the packages it reads are the same.
vale_sync=(exec vale@3.32.0 -- vale sync --if-needed)
(cd "${HOME}" && mise -C "${DOTFILES}" "${vale_sync[@]}")
(cd "${DOTFILES}" && mise "${vale_sync[@]}")
mise -C "${DOTFILES}" run setup
mise -C "${DOTFILES}" run stubs
mkdir -p "$(dirname "${STUBS_MARKER}")"
touch "${STUBS_MARKER}"
restore_git user.name "${git_name}"
restore_git user.email "${git_email}"
restore_git user.signingkey "${git_signingkey}"

# ~/.zshenv sets ZDOTDIR=~/.config/zsh, so zsh no longer reads these from ~.
for f in .zshrc .zprofile .zlogin .zlogout; do
    if [[ -e "${HOME}/${f}" || -L "${HOME}/${f}" ]]; then
        echo "warning: zsh now skips ~/${f}; move what you need into ~/.config/zsh/${f}" >&2
    fi
done
# The git stub, ~/.config/git/config, replaced config.local and doesn't read it.
if [[ -e "${HOME}/.config/git/config.local" ]]; then
    echo "warning: git no longer reads ~/.config/git/config.local; move the rest of what you need into ~/.config/git/config" >&2
fi
# `mise run stubs` keeps a git config the machine already had, without the include.
if ! git config --file "${HOME}/.config/git/config" --get-all include.path 2>/dev/null | grep -q 'dotfiles\.gitconfig$'; then
    echo "warning: ~/.config/git/config doesn't include ~/.config/git/dotfiles.gitconfig; add the [include] from ${DOTFILES}/stubs/.config/git/config" >&2
fi
# The shared config has no identity, so each machine sets its own.
if [[ -z "$(git config --global --includes --get user.email)" ]]; then
    echo 'warning: git has no identity; run git config --global user.name "Your Name" and git config --global user.email "you@example.com"' >&2
fi

if [[ -d "${BACKUP_DIR}" ]]; then
    echo "Backed up existing files to ${BACKUP_DIR}"
fi
