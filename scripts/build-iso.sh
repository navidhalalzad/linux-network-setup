#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${LNS_VERSION:-$(sed -n 's/^LNS_VERSION="\([^"]*\)"/\1/p' "$ROOT/src/lns.sh" | head -n1)}"
VERSION="${VERSION:-0.2.4-dev}"
LABEL="LNS_$(printf '%s' "$VERSION" | tr '[:lower:].-' '[:upper:]__' | tr -cd 'A-Z0-9_')"
OUT_DIR="${OUT_DIR:-$ROOT/build}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

for tool in xorriso sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "Missing required tool: $tool" >&2
    exit 1
  }
done

install -m 0644 "$ROOT/src/lns.sh" "$STAGE/lns.sh"
install -m 0644 "$ROOT/src/start.sh" "$STAGE/start.sh"
install -m 0644 "$ROOT/README.md" "$STAGE/README.txt"
install -m 0644 "$ROOT/CHANGELOG.md" "$STAGE/changelog.txt"

(
  cd "$STAGE"
  sha256sum lns.sh start.sh README.txt changelog.txt > sha256.txt
)

mkdir -p "$OUT_DIR"
ISO="$OUT_DIR/linux-network-setup-$VERSION-amd64.iso"
xorriso -as mkisofs \
  -r -J -joliet-long \
  -V "$LABEL" \
  -o "$ISO" \
  "$STAGE"

echo "Created: $ISO"
(cd "$OUT_DIR" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256")
cat "$ISO.sha256"
