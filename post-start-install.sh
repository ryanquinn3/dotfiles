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


# New environments get Ona's default 30-minute inactivity auto-stop. Inside an
# environment the ona CLI is authenticated as that environment and may update
# its own settings, so raise the timeout here. The value sticks to the
# environment, so this is idempotent on restarts and covers every new one.
if command -v ona >/dev/null 2>&1; then
  timeout 60 ona environment update --inactivity-timeout 8h >/dev/null ||
    echo "WARNING: could not set the Ona inactivity timeout to 8h" >&2
fi
