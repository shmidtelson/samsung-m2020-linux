#!/usr/bin/env bash
# Build and install the pinned SpliX revision on a non-Arch system.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
COMMIT=7a679e8edae0b4be3a8392f97538f210988c71f5
WORKDIR="${TMPDIR:-/tmp}/splix-m2020-build"

need_root() {
  if [[ ${EUID} -ne 0 ]]; then
    echo "Re-run as root for the install step, or use sudo $0" >&2
    exit 1
  fi
}

command -v git >/dev/null
command -v make >/dev/null
command -v pkg-config >/dev/null

rm -rf "$WORKDIR"
git clone https://github.com/OpenPrinting/splix.git "$WORKDIR"
git -C "$WORKDIR" checkout "$COMMIT"
patch -d "$WORKDIR" -Np1 -i "$ROOT/splix-ldflags.patch"
grep -q 'header.cupsBytesPerLine' "$WORKDIR/src/document.cpp"

make -C "$WORKDIR" drv
make -C "$WORKDIR" all

need_root
make -C "$WORKDIR" install
install -Dm644 "$ROOT/samsung-m2020.usb-quirks" \
  /usr/share/cups/usb/samsung-m2020.usb-quirks

echo "Installed SpliX $COMMIT"
echo "Add the queue with: $ROOT/scripts/add-queue.sh"
