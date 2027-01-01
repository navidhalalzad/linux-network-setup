#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LNS="${ROOT}/src/lns.sh"
START="${ROOT}/src/start.sh"

command -v bash >/dev/null
bash -n "$LNS"
bash -n "$START"

version="$(bash "$LNS" --version)"
[[ "$version" == "LNS 0.2.4-dev" ]] || {
  printf 'Unexpected version output: %s\n' "$version" >&2
  exit 1
}

help_output="$(bash "$LNS" --help)"
grep -q -- '--dry-run' <<<"$help_output"
grep -q -- '--restore' <<<"$help_output"
grep -q -- '--takeover-existing' <<<"$help_output"

printf 'LNS checks passed. (No network configuration was changed.)\n'
