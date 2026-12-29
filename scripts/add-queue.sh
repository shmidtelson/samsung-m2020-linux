#!/usr/bin/env bash
# Add or refresh a CUPS queue for Samsung M2020 without probing the USB
# backend. Discovery via `lpinfo -v` can send SET_CONFIGURATION to this
# printer and leave it unusable until a full power drain.
set -euo pipefail

QUEUE_NAME="${QUEUE_NAME:-Samsung_M2020}"
PPD="${PPD:-/usr/share/cups/model/samsung/m2020.ppd}"
PAGE_SIZE="${PAGE_SIZE:-A4}"
SELF=$(readlink -f "$0")

need_root() {
  if [[ ${EUID} -ne 0 ]]; then
    if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
      exec sudo -E "$SELF" "$@"
    fi
    if command -v pkexec >/dev/null 2>&1; then
      exec pkexec env QUEUE_NAME="$QUEUE_NAME" PPD="$PPD" PAGE_SIZE="$PAGE_SIZE" "$SELF" "$@"
    fi
    echo "Run as root: $SELF" >&2
    exit 1
  fi
}

find_printer_dir() {
  local dir vendor product
  for dir in /sys/bus/usb/devices/*; do
    [[ -f $dir/idVendor && -f $dir/idProduct ]] || continue
    vendor=$(<"$dir/idVendor")
    product=$(<"$dir/idProduct")
    if [[ $vendor == 04e8 && $product == 3321 ]]; then
      printf '%s\n' "$dir"
      return 0
    fi
  done
  return 1
}

ieee1284_field() {
  local data=$1 key=$2
  sed -n "s/.*${key}:\\([^;]*\\).*/\\1/p" <<<"$data" | head -n1
}

urlencode() {
  python -c 'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$1"
}

need_root "$@"

if [[ ! -f $PPD ]]; then
  echo "PPD not found: $PPD" >&2
  echo "Install the splix-git package from this repository first." >&2
  exit 1
fi

if ! printer_dir=$(find_printer_dir); then
  echo "Samsung M2020 (04e8:3321) is not visible on USB." >&2
  echo "Power the printer off, unplug USB, wait 10 seconds, then reconnect." >&2
  exit 1
fi

serial=$(<"$printer_dir/serial")
ieee=""
for cand in "$printer_dir"/*:*/ieee1284_id; do
  if [[ -f $cand ]]; then
    ieee=$(tr -d '\0' <"$cand")
    break
  fi
done

mfg=$(ieee1284_field "$ieee" MFG)
mdl=$(ieee1284_field "$ieee" MDL)
mfg=${mfg:-Samsung}
mdl=${mdl:-M2020 Series}

uri="usb://${mfg}/$(urlencode "$mdl")?serial=$(urlencode "$serial")"

echo "Printer sysfs: $printer_dir"
echo "IEEE-1284: ${ieee:-unavailable}"
echo "Queue URI: $uri"

lpadmin -p "$QUEUE_NAME" -E -v "$uri" -P "$PPD" \
  -D "Samsung M2020 Series" -L "USB" \
  -o "PageSize=${PAGE_SIZE}"
lpadmin -d "$QUEUE_NAME"
cupsenable "$QUEUE_NAME" || true
cupsaccept "$QUEUE_NAME" || true
lpoptions -d "$QUEUE_NAME" -o "PageSize=${PAGE_SIZE}" >/dev/null

echo
lpstat -t
echo
echo "Default queue: $QUEUE_NAME (PageSize=${PAGE_SIZE})"
echo "Print a test page with:"
echo "  lp -d $QUEUE_NAME /usr/share/cups/data/default-testpage.pdf"
