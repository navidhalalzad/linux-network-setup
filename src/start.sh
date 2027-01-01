#!/usr/bin/env bash
set -Eeuo pipefail
MEDIA_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec bash "${MEDIA_DIR}/lns.sh" "$@"
