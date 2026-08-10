#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/.." && pwd)"

# shellcheck source=../lib/lint.sh
source "$ROOT_DIR/lib/lint.sh"

failures=0

fail() {
  printf 'not ok: %s\n' "$*" >&2
  failures=$((failures + 1))
}

pass() {
  printf 'ok: %s\n' "$*"
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  local label="$3"
  if [[ "$expected" == "$actual" ]]; then
    pass "$label"
  else
    fail "$label (expected '$expected', got '$actual')"
  fi
}

make_temp_repo() {
  local tmp
  tmp="$(mktemp -d)"
  mkdir -p "$tmp/bin" "$tmp/lib" "$tmp/vendor"
  printf '#!/usr/bin/env bash\ntrue\n' > "$tmp/bin/good.sh"
  printf '#!/usr/bin/env bash\ntrue\n' > "$tmp/vendor/skip.sh"
  printf '%s\n' "$tmp"
}

test_config_value() {
  local tmp
  tmp="$(mktemp -d)"
  printf 'paths: bin lib\nexclude: vendor\nseverity: warning\n' > "$tmp/lint.yml"
  assert_eq "bin lib" "$(config_value paths "$tmp/lint.yml")" "reads paths"
  assert_eq "warning" "$(config_value severity "$tmp/lint.yml")" "reads severity"
  rm -rf "$tmp"
}

test_load_config_defaults() {
  local tmp
  tmp="$(mktemp -d)"
  printf 'paths: bin\n' > "$tmp/lint.yml"
  load_config "$tmp/lint.yml"
  assert_eq "error" "$LINT_SEVERITY" "defaults severity"
  rm -rf "$tmp"
}

test_collect_files_excludes_vendor() {
  local tmp
  tmp="$(make_temp_repo)"
  ROOT_DIR="$tmp"
  LINT_PATHS="bin vendor"
  LINT_EXCLUDE="vendor"
  collect_files
  assert_eq "1" "${#FILES[@]}" "finds one shell file"
  assert_eq "bin/good.sh" "${FILES[0]}" "keeps bin file"
  rm -rf "$tmp"
}

test_bash_syntax_detects_error() {
  local tmp
  tmp="$(mktemp -d)"
  printf '#!/usr/bin/env bash\nif then\n' > "$tmp/bad.sh"
  ROOT_DIR="$tmp"
  LINT_PATHS="."
  LINT_EXCLUDE=""
  collect_files
  if run_bash_syntax >/dev/null 2>&1; then
    fail "reports syntax error"
  else
    pass "reports syntax error"
  fi
  rm -rf "$tmp"
}

test_config_value
test_load_config_defaults
test_collect_files_excludes_vendor
test_bash_syntax_detects_error

if (( failures > 0 )); then
  printf '%s test(s) failed\n' "$failures" >&2
  exit 1
fi

printf 'all tests passed\n'
