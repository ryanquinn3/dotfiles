# .zshenv - sourced for ALL shells (interactive, non-interactive, scripts).
# Put environment here (PATH, exports, EDITOR) so non-interactive shells
# (ssh commands, scripts, fzf/preview subshells) see it. Interactive-only
# config (plugins, prompt, keybinds, completion) belongs in .zshrc.

export LANG=en_US.UTF-8
export DOCKER_BUILDKIT=1

[[ -f "$HOME/.zshenv.old" ]] && source "$HOME/.zshenv.old"
[[ -f "$HOME/.env.local" ]] && source "$HOME/.env.local"

if [ -f /etc/profile.d/ona-secrets.sh ]; then
  source /etc/profile.d/ona-secrets.sh
fi

# init brew early (before fzf/completion) so brew tools win over older system
# copies (e.g. apt fzf without --zsh). brew usually isn't on PATH in a fresh
# shell, so try it directly, then fall back to the canonical install prefixes;
# shellenv then sets PATH/MANPATH/etc.
if [[ -z "$HOMEBREW_PREFIX" ]]; then
  for brew_bin in brew /opt/homebrew/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    if command -v "$brew_bin" >/dev/null 2>&1; then
      eval "$("$brew_bin" shellenv)"
      break
    fi
  done
fi

# keep PATH entries unique so re-sourcing in subshells doesn't duplicate them
typeset -U path PATH
export PATH="$PATH:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$HOME/.cargo/bin:/usr/local/opt/openssl@1.1/bin:$HOME/.local/bin"

# Preserve pnpm's macOS home and executable path.
if [[ $OSTYPE == darwin* ]]; then
  export PNPM_HOME="$HOME/Library/pnpm"
  export PATH="$PNPM_HOME/bin:$PATH"
fi


export ZSH_COMPLETIONS_DIR="$HOME/.zsh/completions"
# Editor: inside a VS Code / CDE integrated terminal use code, else gcode.
# On macOS .local-config overrides this to `fresh`; in CDEs nothing overrides
# it, so this block is the source of truth there. (see .zshrc sourcing order)
if [[ -n "$VSCODE_GIT_IPC_HANDLE" ]]; then
  export GIT_EDITOR="code --wait"
  export EDITOR="code --wait"
else
  export GIT_EDITOR="gcode --wait"
  export EDITOR="gcode --wait"
fi

[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
