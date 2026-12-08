# Workspace archives are persisted on EFS; S3 is an optional off-box backup.
export DEV_WORKSPACE_DIR=".ai-dev"
export DEV_ARCHIVE_DIR="$HOME/ai-dev-archives"
export DEV_S3_ARCHIVE_PREFIX="s3://vanta-dev-codespace-assets/ryanquinn3/ai-dev-archives"

# Save workspace archives locally (DEV_ARCHIVE_DIR is persisted on EFS).
function dev-workspace-archive(){
  mkdir -p "$DEV_ARCHIVE_DIR" || return 1

  (
    cd /workspaces/obsidian || return 1
    local dirs=()
    while IFS= read -r d; do
      dirs+=("$d")
    done < <(find . -type d -name ".ai-dev" | sed 's|^\./||')

    if [[ ${#dirs[@]} -eq 0 ]]; then
      echo "No .ai-dev directories found"
      return 1
    fi

    zmodload zsh/stat
    zmodload zsh/datetime
    local latest_mtime=0
    local m
    while IFS= read -r -d '' f; do
      m=$(zstat +mtime "$f")
      (( m > latest_mtime )) && latest_mtime=$m
    done < <(find "${dirs[@]}" -type f -print0)
    local timestamp=$(strftime '%Y-%m-%dT%H-%M-%S' "$latest_mtime")
    local archive="$DEV_ARCHIVE_DIR/${timestamp}.tar.gz"

    if [[ ! -f "$archive" ]]; then
      tar czf "$archive" --exclude="node_modules" "${dirs[@]}" || {
        rm -f "$archive"
        return 1
      }
    fi

    ln -sf "$archive" "$DEV_ARCHIVE_DIR/latest" || return 1
    echo "$archive"
  )
}

function dev-workspace-push(){
  dev-workspace-archive
}

# Optional off-box backup; the normal push/pull workflow does not use S3.
function dev-workspace-backup(){
  local archive
  archive=$(dev-workspace-archive)
  if [[ $? -ne 0 ]]; then
    echo "Archive failed"
    return 1
  fi

  local filename=$(basename "$archive")
  aws-vault exec devadmin -- aws s3 cp "$archive" "$DEV_S3_ARCHIVE_PREFIX/$filename"
}

function dev-workspace-pull(){
  local archive="$DEV_ARCHIVE_DIR/latest"
  if [[ ! -f "$archive" ]]; then
    echo "No latest archive found in $DEV_ARCHIVE_DIR"
    return 1
  fi

  (cd /workspaces/obsidian && tar xzf "$archive") || return 1
  echo "Restored from $archive"
}

# Archive a directory to EFS so it survives box recreation.
# Build on local disk first, then copy to EFS: streaming gzip straight to the
# network drive interleaves compression with per-write NFS latency, whereas a
# single bulk copy of the finished archive saturates EFS throughput.
function _brew_dir_archive(){
  local src="$1" archive="$2" name="$3"
  if [[ ! -d "$src" ]]; then
    echo "$name not found at $src"
    return 1
  fi

  mkdir -p "$(dirname "$archive")"
  local tmp="${TMPDIR:-/tmp}/${name}.$$.tar.gz"
  tar czf "$tmp" -C "$src" . || { rm -f "$tmp"; return 1; }
  mv "$tmp" "$archive"
  echo "Archived $src -> $archive"
}

# Restore a directory from its EFS archive. Only extracts files missing from the
# target; never overwrites existing ones.
function _brew_dir_restore(){
  local archive="$1" dest="$2"
  if [[ ! -f "$archive" ]]; then
    echo "Archive not found at $archive"
    return 1
  fi

  mkdir -p "$dest"
  tar xzf "$archive" -C "$dest" --skip-old-files
  echo "Restored $archive -> $dest"
}

brew-prefix-archive() {
  local prefix;
  prefix=$(brew --prefix) || return 1
  _brew_dir_archive "$prefix" "$HOME/efs/brew-prefix.tar.gz" "brew-prefix"
}

brew-prefix-restore() {
  local prefix;
  prefix=$(brew --prefix) || return 1
  _brew_dir_restore "$HOME/efs/brew-prefix.tar.gz" "$prefix"
}
