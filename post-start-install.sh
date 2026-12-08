#!/usr/bin/env zsh
source ~/.zsh/host/cde-workspace.zsh || exit 1

log(){
  printf "[%s] %s\n" "post-start-install" "$1"
}

log "Setting up efs links"
setup-efs

log "Restoring dev workspace"
dev-workspace-pull

log "Restoring brew prefix"
brew-prefix-restore

log "Running brew bundle"
time_start=$(date +%s)
# Don't upgrade already-installed formulae during bootstrap; just install
# what's missing. Scoped to this call only, not exported globally.
HOMEBREW_BUNDLE_NO_UPGRADE=1 install-apps
time_end=$(date +%s)
log "Brew bundle completed in $((time_end - time_start)) seconds"
command -v pi >/dev/null 2>&1 || npm install -g --ignore-scripts @earendil-works/pi-coding-agent
log "Restoring git ignore"
cat ~/.config/git/ignore > .git/info/exclude
