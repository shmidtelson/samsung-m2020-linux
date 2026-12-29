#!/usr/bin/env bash
# Install CUPS + the pinned SpliX package and add a Samsung M2020 queue.
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
cd "$ROOT"

if ! command -v pacman >/dev/null 2>&1; then
  echo "This installer is for Arch Linux / CachyOS." >&2
  exit 1
fi

run_root() {
  if [[ ${EUID} -eq 0 ]]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    sudo "$@"
  elif command -v pkexec >/dev/null 2>&1; then
    pkexec "$@"
  else
    echo "Need root privileges for: $*" >&2
    exit 1
  fi
}

echo "==> Installing print stack packages"
run_root pacman -S --needed --noconfirm \
  base-devel git cups cups-filters cups-pdf cups-pk-helper print-manager \
  ghostscript jbigkit libcups recode python

echo "==> Enabling CUPS"
run_root systemctl enable --now cups

echo "==> Building splix-git"
makepkg -f --noconfirm

pkg=$(ls -1t "$ROOT"/splix-git-*.pkg.tar.zst | head -n1)
echo "==> Installing $pkg"
run_root pacman -U --noconfirm --overwrite '*' "$pkg"

if getent group lp >/dev/null && id -nG "${SUDO_USER:-$USER}" | grep -qw lp; then
  :
else
  echo "Add your user to the lp group, then log out and back in:"
  echo "  sudo usermod -aG lp $USER"
fi

echo "==> Adding queue"
"$ROOT/scripts/add-queue.sh"

echo
echo "Done. Send a test page only after the printer is idle:"
echo "  lp -d Samsung_M2020 /usr/share/cups/data/default-testpage.pdf"
