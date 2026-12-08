if [ -f /etc/profile.d/ona-secrets.sh ]; then
  source /etc/profile.d/ona-secrets.sh
fi

# # Auto-mount EFS on a fresh box (first interactive shell only)
if [ -n "$EFS_MOUNT_POINT" ] && ! mountpoint -q "$EFS_MOUNT_POINT"; then
  sudo EFS_MOUNT_POINT="$EFS_MOUNT_POINT" GITHUB_USER="$GITHUB_USER" \
    /workspaces/obsidian/.devcontainer/bin/efs-mount "$EFS_MOUNT_POINT" \
    && setup-efs
fi

# config for codespaces
export DEV_LOG_FORMAT="json"
export DOCKER_CONFIG=$HOME/.docker

# vscode bindings to make separate terminals be able to connect to vscode remote
function vscode_server_bin_path(){
  ls -td "$HOME"/.vscode-server/cli/servers/Stable-*(N) 2>/dev/null | head -1
}

vscode_server_dir=$(vscode_server_bin_path)
# Refresh the IPC socket on every shell startup. VS Code can replace it while
# an existing terminal is open, so do not preserve an inherited stale value.
sock_path=$(ls -t /tmp/vscode-ipc-*(N) 2>/dev/null | head -n 1)
if [[ -n "$sock_path" ]]; then
  export VSCODE_IPC_HOOK_CLI="$sock_path"
else
  unset VSCODE_IPC_HOOK_CLI
fi

if [[ -n "$vscode_server_dir" ]]; then
  export PATH="${vscode_server_dir}server/bin/remote-cli:$PATH"
fi

# Resolve the server and IPC socket at invocation time; both can change while
# this terminal remains open.
unset BROWSER
if (( $+commands[vscode-browser] )); then
  export BROWSER="$(command -v vscode-browser)"
fi

function code(){
  # if VSCODE_IPC_HOOK_CLI is not set, find the latest vscode ipc hook socket and set it
  if [ -z "$VSCODE_IPC_HOOK_CLI" ]; then
    export VSCODE_IPC_HOOK_CLI=$(ls -t /tmp/vscode-ipc-*(N) 2>/dev/null | head -n 1)
  fi
  command code --reuse-window "$@"
}


export CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY=1
export VANTA_LINT_HOOK_ON_EDIT_ENABLED="false"

# Claude Code plugins loaded on every cde (overrides the default set in
# claude.zsh, which is sourced earlier). A cde is always the obsidian work box,
# so compose the work profile here. Append work plugins as they are built, e.g.
#   _CLAUDE_PLUGINS=(architecture writing work-obsidian)
_CLAUDE_PLUGINS=(architecture writing)

# A cde is a personal sandbox, so skip permission prompts on every invocation
# (overrides the default empty set in claude.zsh, which is sourced earlier).
_CLAUDE_DEFAULT_ARGS=(--permission-mode auto)

source ~/.zsh/host/cde-workspace.zsh

WC_PKG="@vanta/web-client"

[[ "$TERM_PROGRAM" == "vscode" ]] && . "$(code --locate-shell-integration-path zsh)"

[ -z "$DOT_FILES" ] && export DOT_FILES="$HOME/dotfiles"

# use personal gh token for gh cli
alias pgh="GH_TOKEN=$GH_GIST_TOKEN gh"

# aliases
alias gt="turbo generate-types --output-logs errors-only --filter @vanta/web --filter $WC_PKG"
alias gtc="turbo generate-types --output-logs errors-only --filter $WC_PKG"
alias syncdot="(cd $DOT_FILES && git pull --quiet) && rz"

alias tbr="_run_turbo_task"
alias jfz="_run_just"

alias brew_bundle="(cd $DOT_FILES && brew bundle --file brew/BrewFile) && rz"

alias start_web="just dev-start-web -d"
alias sm="docker compose up --detach mongo.internal"
alias rstc="restart_container"
alias rstc_w="restart_container web.internal"
alias rstc_wc="restart_container obsidian_web-client.internal_1"
# Keep cat usable on fresh environments where bat is not installed yet.
if (( $+commands[bat] )); then
  alias cat="bat"
fi
alias logs_web="docker compose logs web.internal --tail 100 --no-log-prefix"
alias logs_wc="docker compose logs web-client.internal --tail 100 --no-log-prefix"

# dont let homebrew version mess with system python
alias python3="/usr/bin/python3"

alias pr_create="gh pr create --draft --editor --template pull_request_template.md --base main"

# fzf
export FZF_DEFAULT_COMMAND="$SHELL -c 'fd --hidden --strip-cwd-prefix --exclude .git --no-ignore-vcs'"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND="$SHELL -c 'fd --type=d --hidden --strip-cwd-prefix --exclude .git --no-ignore-vcs'"

# Functions

function startc(){
  docker compose up -d "$1.internal"
}

function restart_container() {
  docker_ps | grep $1 | xargs -I {} docker restart {}
}

# new branch from main
nb(){
  # check if branch name is provided
  if [ -z "$1" ]; then
    echo "Usage: nb <branch-name>"
    return 1
  fi
  # if branch name doesnt start with rq/, prepend it, set to other variale
  if [[ "$1" != rq/* ]]; then
    branch_name="rq/$1"
  else
    branch_name="$1"
  fi

  syncb && gco -b "$branch_name" main
}

lint_ts(){
  files_to_lint=$(git diff HEAD --name-only --diff-filter=d | grep -E '.tsx?$')
  echo "Linting $(echo $files_to_lint | wc -l) files"
  start=`date +%s`
  npx eslint --quiet --fix $(git diff HEAD --name-only --diff-filter=d | grep -E '.tsx?$' )
  end=`date +%s`
  runtime=$((end-start))
  echo "Linted in $runtime seconds"
}

logs(){
  docker compose logs $1.internal --tail 100 --no-log-prefix $2
}

# emit a docker containers logs as json with some logic to drop annoying fields
logs_json(){
  logs "$1" "${@:2}" | jq -R '. as $line | try (fromjson | del(.dd, .networkInfo)) catch { message: $line }'
}


function logs_ts(){
  local service=$1
  if [[ -z "$service" ]]; then
    echo "Usage: logs_ts <service-name>"
    return 1
  fi
  docker compose logs "$service.internal" --no-log-prefix -f \
  | grep --line-buffered '^{' \
  | jq --unbuffered -c '. + {timestamp: (now | strflocaltime("%Y-%m-%dT%H:%M:%S%Z"))}'
}


# check if python is /workspaces/obsidian/.venv/bin and only activate if is not
if [ "$(which python)" != "/workspaces/obsidian/.venv/bin/python" ]; then
  source /workspaces/obsidian/.venv/bin/activate
fi



gen_completion docker

gen_completion turbo

function new_prompt(){
  [ -z "$1" ] && { echo "Usage: new_prompt NAME"; return 1; }
  touch .ai-dev/$1.md
}


# Fast turbo task runner with fzf selection
# Caches task list in temp file for performance
# Output format: $PACKAGE_NAME#$TASK_NAME
# Ignores the "//" package
# To refresh cache: rm /tmp/.turbo_tasks_cache
function _run_turbo_task() {
  local cache_file="/tmp/.turbo_tasks_cache"

  # Check if cache exists
  if [[ -f "$cache_file" ]]; then
    # Use cached tasks
    local flat_tasks
    flat_tasks=$(<"$cache_file")
  else
    # Generate fresh task list and cache it
    local task_json
    # pipe stderr to /dev/null to avoid noisy output
    task_json=$(turbo query "query { packages { items { name tasks { items { name} }} } }" 2>/dev/null)

    local flat_tasks
    flat_tasks=$(echo "$task_json" | jq -r '.data.packages.items[] | select(.name != "//") | .name as $pkg | .tasks.items[].name | "\($pkg)#\(.)"')

    # Cache the result
    echo "$flat_tasks" > "$cache_file"
  fi

  # Use fzf to select and run task
  local selected_task
  selected_task=$(print -r -- "$flat_tasks" | fzf)
  # tasks will look like "@vanta/{package}#{task-name}"
  # want to run turbo $TASK_NAME --filter=@vanta/{package}
  TASK_NAME="${selected_task##*#}"
  PACKAGE_NAME="${selected_task%%#*}"
   if [[ -n "$selected_task" ]]; then

    # what you actually execute (properly quoted)
    local command="turbo "$TASK_NAME" --filter="$PACKAGE_NAME" --output-logs=\"errors-only\""
    eval $command

    print -s -- "$command"        # append to zsh history without expansion
  fi
}

function _run_just(){
  recipe=$(just | bat | fzf | awk '{ print $1 }')
   history -s "just $recipe"
  just $recipe
}

