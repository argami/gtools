#!/bin/bash
# Optional helper: checks the CLI tools gtools rules and skills rely on and offers to install missing ones.
# Run it yourself (nothing calls it automatically): bash scripts/setup.sh
need="gh jq shellcheck cymbal rtk acli"
brew_pkg() { case "$1" in gh) echo gh;; jq) echo jq;; shellcheck) echo shellcheck;; cymbal) echo 1broseidon/tap/cymbal;; rtk) echo rtk-ai/tap/rtk;; acli) echo atlassian/homebrew-acli/acli;; esac; }
for t in $need; do
  command -v "$t" >/dev/null 2>&1 && { echo "ok      $t"; continue; }
  echo "missing $t"
  command -v brew >/dev/null 2>&1 || { echo "        install it manually (Homebrew not found)"; continue; }
  read -r -p "        brew install $(brew_pkg "$t")? [y/N] " a
  [ "$a" = y ] && brew install "$(brew_pkg "$t")"
done
echo "Environment variables are documented in the README (Configuration)."
