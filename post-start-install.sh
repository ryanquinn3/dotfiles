#!/bin/env bash
# echo "Restoring dev workspace"
# dev-workspace-pull

# echo "Restoring brew prefix"
# brew-prefix-restore

# echo "Running brew bundle"
# time_start=$(date +%s)
# # Don't upgrade already-installed formulae during bootstrap; just install
# # what's missing. Scoped to this call only, not exported globally.
# HOMEBREW_BUNDLE_NO_UPGRADE=1 install-apps
# time_end=$(date +%s)
# echo "Brew bundle completed in $((time_end - time_start)) seconds"
command -v pi >/dev/null 2>&1 || npm install -g --ignore-scripts @earendil-works/pi-coding-agent
echo "Restoring git ignore"
cat ~/.config/git/ignore > .git/info/exclude
