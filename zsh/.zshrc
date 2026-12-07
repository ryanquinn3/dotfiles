# Ona's devcontainer tooling may run interactive login shells without a TTY
# to inspect the environment. Avoid terminal plugins and commands in that case;
# real terminal sessions still load the full interactive configuration.
if [[ -n "$IS_ON_ONA" && ! -t 0 && ! -t 1 ]]; then
  return
fi

# Set ZSHRC_PROFILE=1 before launching zsh to profile startup;
# the matching `zprof` report is printed at the end of this file.
[ -n "$ZSHRC_PROFILE" ] && zmodload zsh/zprof
# ZSH config

ENABLE_CORRECTION="true"
COMPLETION_WAITING_DOTS="true"
ZSH_DISABLE_COMPFIX="true"
export ZSH_CACHE_DIR="$HOME/.oh-my-zsh/cache"
export ZSH_COMPDUMP="$ZSH_CACHE_DIR/.zcompdump"
export ZSH_PLUGIN_DIR="$HOME/.oh-my-zsh/custom/plugins"
##########
# HISTORY
##########

HISTFILE=$HOME/.zsh_history
HISTSIZE=110000
SAVEHIST=100000
# Immediately append to history file:
setopt INC_APPEND_HISTORY
# Record timestamp in history:
setopt EXTENDED_HISTORY
# Expire duplicate entries first when trimming history:
setopt HIST_EXPIRE_DUPS_FIRST
# Dont record an entry that was just recorded again:
setopt HIST_IGNORE_DUPS
# Delete old recorded entry if new entry is a duplicate:
setopt HIST_IGNORE_ALL_DUPS
# Do not display a line previously found:
setopt HIST_FIND_NO_DUPS
# Dont record an entry starting with a space:
setopt HIST_IGNORE_SPACE
# Dont write duplicate entries in the history file:
setopt HIST_SAVE_NO_DUPS
# Share history between all sessions:
setopt SHARE_HISTORY
# Execute commands using history (e.g.: using !$) immediately:
unsetopt HIST_VERIFY

unsetopt HIST_SAVE_BY_COPY

# env (PATH, LANG, EDITOR, exports) lives in .zshenv
export ZSH="$HOME/.oh-my-zsh"
export ZSHRC="$HOME/.zshrc"

fpath=(~/.zsh/completions $fpath)



plugins=(git fzf-tab zsh-yarn-completions tmux)
source $ZSH/oh-my-zsh.sh


# fzf (--zsh needs fzf >= 0.48; guard so an older system fzf doesn't error)
if fzf --zsh >/dev/null 2>&1; then
  source <(fzf --zsh)
fi
export FZF_DEFAULT_COMMAND="fd --hidden --strip-cwd-prefix --no-ignore-vcs"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND="fd --type=d --hidden --strip-cwd-prefix --no-ignore-vcs"
export FZF_CTRL_T_OPTS="
  --walker-skip .git,node_modules,target
  --preview 'bat -n --color=always {}'
  --bind 'ctrl-/:change-preview-window(down|hidden|)'"

# disable sort when completing `git checkout`
zstyle ':completion:*:git-checkout:*' sort false
# include hidden files in file completion without typing a leading "."
setopt GLOB_DOTS
# order file completions by modification time (newest first) instead of alphabetically
zstyle ':completion:*' file-sort modification
# don't let zsh's completion system (or fzf-tab) re-sort matches alphabetically over file-sort's ordering
zstyle ':completion:*' sort false
# set descriptions format to enable group support
zstyle ':completion:*:descriptions' format '[%d]'
# set list-colors to enable filename colorizing
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
# force zsh not to show completion menu, which allows fzf-tab to capture the unambiguous prefix
zstyle ':completion:*' menu no
zstyle ':fzf-tab:*' fzf-flags --color=fg:1,fg+:2 --bind=tab:accept --preview-window='right:60%' --no-sort
# zstyle ':fzf-tab:*' fzf-command ftb-tmux-popup
# preview directory's content with exa when completing cd
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'tree -C $realpath | head -200'
# when completing a command name, preview what it resolves to
# (alias target, function body, or binary path + tldr). source our
# alias/function files (fzf runs previews in a non-interactive shell
# that hasn't loaded rc) then resolve.
zstyle ':fzf-tab:complete:-command-:*' fzf-preview \
  'for f in ~/.zsh/*.zsh; do source "$f"; done 2>/dev/null; cmd_preview $word'
# switch group using `,` and `.`
zstyle ':fzf-tab:*' switch-group ',' '.'
# zstyle ':fzf-tab:*' fzf-flags --preview 'bat -n --color=always {}'


# load topic files (cross-platform), then the machine-specific host overlay last
for f in ~/.zsh/*.zsh(N); do source "$f"; done
if [[ -n "$IS_ON_ONA" ]]; then
  source ~/.zsh/host/cde.zsh
elif [[ $OSTYPE == 'darwin'* ]]; then
  source ~/.zsh/host/macos.zsh
fi

# if zoxide is installed, initialize it
[ -x "$(command -v zoxide)" ] && eval "$(zoxide init zsh)"

load_plugin "zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"


# if starship is installed, initialize it 
[ -x "$(command -v starship)" ] && eval "$(starship init zsh)"

# if television is installed, initialize it
[ -x "$(command -v tv)" ] && eval "$(tv init zsh)"

# if deja is installed, initialize it
export DEJA_CYCLE_KEY=
[ -x "$(command -v deja)" ] && eval "$(deja init zsh)"

# print startup profile if ZSHRC_PROFILE was set (see top of file)
[ -n "$ZSHRC_PROFILE" ] && zprof
