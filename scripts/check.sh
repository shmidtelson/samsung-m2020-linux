#!/usr/bin/env bash
# Collect a short diagnostic of Samsung M2020 printing on this machine.
set -euo pipefail

echo "== USB =="
lsusb -d 04e8:3321 || echo "M2020 is not enumerated"
ls -l /dev/usb/lp0 2>/dev/null || echo "no /dev/usb/lp0"

echo
echo "== IEEE-1284 =="
found=0
for f in /sys/bus/usb/devices/*:*/ieee1284_id; do
  [[ -f $f ]] || continue
  if grep -q 'MDL:M2020' "$f" 2>/dev/null; then
    echo "$f: $(tr -d '\0' <"$f")"
    found=1
  fi
done
[[ $found -eq 1 ]] || echo "no M2020 IEEE-1284 id"

echo
echo "== CUPS =="
systemctl is-active cups || true
cups-config --version 2>/dev/null || true
lpstat -t || true

echo
echo "== Driver =="
pacman -Q splix-git splix cups libcups 2>/dev/null || true
ls -l /usr/lib/cups/filter/rastertoqpdl /usr/share/cups/model/samsung/m2020.ppd 2>/dev/null || true
if [[ -f /usr/share/cups/model/samsung/m2020.ppd ]]; then
  grep -E 'SpecialBandWidth|ModelName|NickName' /usr/share/cups/model/samsung/m2020.ppd || true
fi

echo
echo "== USB backend quirks =="
ls -l /usr/share/cups/usb || true
if grep -a -q 'no-alt-set' /usr/lib/cups/backend/usb 2>/dev/null; then
  echo "CUPS USB backend understands no-alt-set"
else
  echo "CUPS USB backend does not understand no-alt-set (true for 2.4.21)"
fi
