#!/usr/bin/env bash

set -euo pipefail

# set NODOT to skip installation of dotfiles
# set NOBIN to skip installation of following binaries in PATH
NIXCONF_REF="${1:-dots}"
FZF_VERSION="0.75.0"
FD_VERSION="10.5.2"
RG_VERSION="15.2.0"
NVIM_VERSION="0.13.0"

fetch() {
  echo "==> Downloading: $1" >&2
  curl -fL "$1"
}

TMPDIR=$(mktemp -d)
RAWDOTS="https://raw.githubusercontent.com/thibautvas/nix-config/$NIXCONF_REF/dotfiles"

# dotfiles proper
if [[ -z "${NODOT+x}" ]]; then
  mkdir -p "$HOME/.config/nvim"
  fetch "$RAWDOTS/bashrc" > "$HOME/.bashrc"
  fetch "$RAWDOTS/gitconfig" > "$HOME/.gitconfig"
  fetch "$RAWDOTS/nvim.lua" > "$HOME/.config/nvim/init.lua"
  fetch "$RAWDOTS/nvim-pack-lock.json" > "$HOME/.config/nvim/nvim-pack-lock.json"
fi

# local binaries
if [[ -z "${NOBIN+x}" ]]; then
  mkdir -p "$HOME"/.local/{bin,opt}
  for url in "junegunn/fzf/releases/download/v$FZF_VERSION/fzf-$FZF_VERSION-linux_amd64.tar.gz" \
             "sharkdp/fd/releases/download/v$FD_VERSION/fd-v$FD_VERSION-x86_64-unknown-linux-gnu.tar.gz" \
             "burntsushi/ripgrep/releases/download/$RG_VERSION/ripgrep-$RG_VERSION-x86_64-unknown-linux-musl.tar.gz" \
             "neovim/neovim/releases/download/v$NVIM_VERSION/nvim-linux-x86_64.tar.gz"
  do
    fetch "https://github.com/$url" | tar -xz -C "$TMPDIR"
  done

  for bin in fzf fd rg; do
    find "$TMPDIR" -type f -name "$bin" -executable -exec cp {} "$HOME/.local/bin" \;
  done

  cp -r "$TMPDIR/nvim-linux-x86_64" "$HOME/.local/opt"
  ln -s "../opt/nvim-linux-x86_64/bin/nvim" "$HOME/.local/bin"
fi
