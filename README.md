# Samsung M2020 on Linux

Working CUPS setup for the **Samsung Xpress M2020** (USB `04e8:3321`, SPL / QPDL).

This printer is a host-based GDI device. It does not speak IPP, PostScript, or PCL. Linux needs:

1. CUPS
2. A SpliX build that reads **whole raster lines** (`header.cupsBytesPerLine`)
3. A queue created from the USB serial, without aggressive USB rediscovery

The recipe was verified on CachyOS with CUPS `2.4.21`, kernel `7.4`, and SpliX commit `7a679e8`.

Russian version: [README.ru.md](README.ru.md)

## Why the usual packages fail

| Piece | What goes wrong |
| --- | --- |
| No CUPS | Nothing accepts print jobs |
| AUR `splix 2.0.2-4` | SpliX 2.0.2 still calls `cupsRasterReadPixels(..., lineSize)`. CUPS 2.4.21 rejects any length other than `cupsBytesPerLine` and the filter gets 0 pixels. See [CUPS #1857](https://github.com/OpenPrinting/cups/issues/1857) and [SpliX 10b1167](https://github.com/OpenPrinting/splix/commit/10b116752ab1fec938271f786fad5220d942f56b). |
| AUR `splix-git` | Still pinned at `2.0.2.r3.g7a80218`, which is **before** the raster fix |
| USB backend discovery | `lpinfo -v` / the CUPS USB backend may send `SET_CONFIGURATION`. On this M2020 that produced `Failed to set configuration 1 for 04e8:3321` and an empty device ID |
| `usbreset` | A host USB reset left the printer unable to enumerate (`error -110`, `unable to enumerate USB device`) until a full power drain |

CUPS 2.4.22 restores multi-line raster reads, but SpliX 2.0.2 still reads a **partial** line, so the git fix remains necessary even after CUPS is upgraded.

## Hardware identity

```text
USB:        04e8:3321 Samsung Electronics Co., Ltd M2020 Series
IEEE-1284:  MFG:Samsung;CMD:SPL,URF,...;MDL:M2020 Series;CID:SA_SPLV3_BW;MODE:SPL3
Protocol:   USB printer class, bidirectional, no IPP-over-USB
Driver:     SpliX rastertoqpdl, PPD m2020.ppd, QPDL SpecialBandWidth: True
```

## Arch Linux / CachyOS

```bash
git clone https://github.com/shmidtelson/samsung-m2020-linux.git
cd samsung-m2020-linux
./scripts/install-arch.sh
lp -d Samsung_M2020 /usr/share/cups/data/default-testpage.pdf
```

If `sudo` is blocked, the scripts fall back to `pkexec`.

Manual package build:

```bash
sudo pacman -S --needed base-devel git cups cups-filters ghostscript jbigkit recode
makepkg -f
sudo pacman -U --overwrite '*' splix-git-*.pkg.tar.zst
sudo systemctl enable --now cups
sudo ./scripts/add-queue.sh
```

The package conflicts with AUR `splix`. Do not install AUR `splix` afterwards: that downgrade puts the broken 2.0.2 filter back.

## Other distributions

Install CUPS, a C++ toolchain, `libcups` / cups development headers, JBIG, Ghostscript, then:

```bash
./scripts/build-generic.sh
sudo ./scripts/add-queue.sh
```

## Add the queue without USB discovery

`scripts/add-queue.sh` reads sysfs (`04e8:3321`, serial, IEEE-1284 ID) and runs `lpadmin` with an explicit URI:

```text
usb://Samsung/M2020%20Series?serial=<printer-serial>
```

Default page size is **A4**. Override with `PAGE_SIZE=Letter`.

## USB quirks

All Samsung printers already match `0x04e8 soft-reset` in `/usr/share/cups/usb/org.cups.usb-quirks`.

This repo also installs:

```text
/usr/share/cups/usb/samsung-m2020.usb-quirks
0x04e8 0x3321 no-alt-set
```

CUPS **master** understands `no-alt-set` and skips redundant `SET_CONFIGURATION` / `SET_INTERFACE`. CUPS **2.4.21 does not**. The installed 2.4.21 backend binary contains no `no-alt-set` string, so the file is ignored on that release and becomes useful after a CUPS upgrade that includes the quirk. Check with:

```bash
grep -a no-alt-set /usr/lib/cups/backend/usb
```

## If the printer disappears from USB

Symptoms: `lsusb` no longer shows `04e8:3321`, kernel logs `unable to enumerate USB device`.

1. Cancel print jobs.
2. Power the printer off.
3. Unplug the USB cable.
4. Wait at least 10 seconds so the printer controller drains.
5. Reconnect USB, then power the printer on.
6. Confirm with `lsusb -d 04e8:3321` **before** opening CUPS discovery tools.

Do **not** run `usbreset 04e8:3321`. Do **not** unbind the USB host controller unless the printer is already gone and a cable reseat did not help.

## Diagnostics

```bash
./scripts/check.sh
```

Useful logs:

```bash
journalctl -k -b | grep -E 'usb |usblp|04e8'
sudo tail -n 80 /var/log/cups/error_log
```

## What this repository does not do

- It does not vendor SpliX sources. The PKGBUILD fetches OpenPrinting/splix at a pinned commit.
- It does not install Samsung Unified Linux Driver (`rastertospl`).
- It does not reset USB devices.

## License

Packaging scripts and documentation: MIT.

SpliX itself remains GPL-2.0-only, as published by OpenPrinting.
