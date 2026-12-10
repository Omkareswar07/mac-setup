#!/usr/bin/env bash
# Set Git name/email, sensible defaults, and create an SSH key if missing.
# (Adapted from mac-dev-setup/scripts/git_config.sh, made Bash 3.2 compatible.)
set -eo pipefail

name="$(git config --global user.name 2>/dev/null || true)"
email="$(git config --global user.email 2>/dev/null || true)"

if [[ -n "$name" && -n "$email" ]]; then
    echo "    Git is configured as: ${name} <${email}>"
    read -rp "    Keep it? [Y/n] " keep
    if [[ "$keep" == [nN]* ]]; then name=""; email=""; fi
fi
if [[ -z "$name" ]]; then
    read -rp "    Your full name: " name
    git config --global user.name "$name"
fi
if [[ -z "$email" ]]; then
    read -rp "    Your email (for commits): " email
    git config --global user.email "$email"
fi

git config --global init.defaultBranch main
git config --global pull.rebase true
git config --global push.autoSetupRemote true
command -v code &>/dev/null && git config --global core.editor "code --wait"
echo "    Git defaults set (main branch, rebase on pull)"

KEY="$HOME/.ssh/id_ed25519"
if [[ -f "$KEY" ]]; then
    echo "    SSH key already exists at $KEY"
else
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
    ssh-keygen -t ed25519 -C "$(git config --global user.email)" -f "$KEY" -N ""
    eval "$(ssh-agent -s)" >/dev/null
    ssh-add "$KEY" 2>/dev/null || true
    echo "    SSH key created"
fi

echo
echo "    Your public key (add it at https://github.com/settings/ssh/new):"
echo "    $(cat "${KEY}.pub")"
echo
