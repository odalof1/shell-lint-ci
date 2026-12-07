#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/.." && pwd)"

# shellcheck source=../lib/lint.sh
source "$ROOT_DIR/lib/lint.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

printf 'paths: bin\n' > "$tmp/lint.yml"
load_config "$tmp/lint.yml"

[[ "$LINT_SEVERITY" == "error" ]] || { printf 'severity fallback failed\n' >&2; exit 1; }
printf 'fallback ok\n'
