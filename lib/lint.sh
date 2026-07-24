# shellcheck shell=bash
# Shared helpers for the shell lint runner.

readonly DEFAULT_CONFIG_REL="config/lint.yml"

log() {
  printf '%s\n' "$*"
}

err() {
  printf 'error: %s\n' "$*" >&2
}

die() {
  err "$*"
  exit 2
}

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

config_value() {
  local key="$1"
  local file="$2"
  local line
  local value

  [[ -f "$file" ]] || return 1

  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(trim "$line")"
    [[ -z "$line" ]] && continue
    if [[ "$line" == "$key:"* ]]; then
      value="${line#*:}"
      trim "$value"
      return 0
    fi
  done < "$file"

  return 1
}

load_config() {
  local config="$1"
  [[ -f "$config" ]] || die "config file not found: $config"

  LINT_PATHS="$(config_value paths "$config" || true)"
  LINT_EXCLUDE="$(config_value exclude "$config" || true)"
  LINT_SEVERITY="$(config_value severity "$config" || true)"

  [[ -n "$LINT_PATHS" ]] || LINT_PATHS="bin lib tests"
  [[ -n "$LINT_SEVERITY" ]] || LINT_SEVERITY="error"

  case "$LINT_SEVERITY" in
    error|warning|info|style) ;;
    *) die "invalid severity in config: $LINT_SEVERITY" ;;
  esac
}

is_excluded() {
  local file="$1"
  local pattern

  [[ -n "${LINT_EXCLUDE:-}" ]] || return 1

  for pattern in $LINT_EXCLUDE; do
    if [[ "$file" == *"$pattern"* ]]; then
      return 0
    fi
  done

  return 1
}

collect_files() {
  FILES=()
  local path
  local file
  local found=0

  for path in $LINT_PATHS; do
    [[ -e "$ROOT_DIR/$path" ]] || continue
    if [[ -f "$ROOT_DIR/$path" ]]; then
      file="$path"
      is_excluded "$file" && continue
      FILES+=("$file")
      found=1
    elif [[ -d "$ROOT_DIR/$path" ]]; then
      while IFS= read -r -d '' file; do
        file="${file#"$ROOT_DIR"/}"
        is_excluded "$file" && continue
        FILES+=("$file")
        found=1
      done < <(find "$ROOT_DIR/$path" -type f \( -name '*.sh' -o -name '*.bash' \) -print0)
    fi
  done

  (( found == 1 )) || die "no shell files found under: $LINT_PATHS"
}

run_bash_syntax() {
  local status=0
  local file

  for file in "${FILES[@]}"; do
    if bash -n "$ROOT_DIR/$file"; then
      log "syntax ok: $file"
    else
      err "syntax failed: $file"
      status=1
    fi
  done

  return "$status"
}

run_shellcheck() {
  local status=0
  local file

  if ! command -v shellcheck >/dev/null 2>&1; then
    log "shellcheck not found; skipped"
    return 0
  fi

  for file in "${FILES[@]}"; do
    if shellcheck -S "$LINT_SEVERITY" "$ROOT_DIR/$file"; then
      log "shellcheck ok: $file"
    else
      err "shellcheck failed: $file"
      status=1
    fi
  done

  return "$status"
}

usage() {
  cat <<'EOF'
Usage: bin/lint-shell [options]

Options:
  --config PATH     Read settings from PATH.
  --no-shellcheck   Run bash -n only.
  -h, --help        Show this help.
EOF
}

main() {
  local config="$ROOT_DIR/$DEFAULT_CONFIG_REL"
  local skip_shellcheck=0
  local status=0

  while (( $# > 0 )); do
    case "$1" in
      --config)
        (( $# >= 2 )) || die "--config needs a value"
        config="$2"
        shift 2
        ;;
      --no-shellcheck)
        skip_shellcheck=1
        shift
        ;;
      -h|--help)
        usage
        return 0
        ;;
      *)
        die "unknown option: $1"
        ;;
    esac
  done

  load_config "$config"
  collect_files

  run_bash_syntax || status=1

  if (( skip_shellcheck == 0 )); then
    run_shellcheck || status=1
  fi

  if (( status == 0 )); then
    log "all checks passed (${#FILES[@]} files)"
  fi

  return "$status"
}
