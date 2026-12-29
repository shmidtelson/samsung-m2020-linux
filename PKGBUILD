# Maintainer: samsung-m2020-linux contributors
# SpliX git pin that includes the CUPS 2.4.21 raster-line fix (10b1167)
# and a Samsung M2020 USB quirk file.

pkgname=splix-git
_pkgname=splix
_commit=7a679e8edae0b4be3a8392f97538f210988c71f5
provides=('splix')
conflicts=('splix')
pkgver=2.0.2.r11.g7a679e8
pkgrel=2
pkgdesc="CUPS drivers for SPL printers, with the CUPS 2.4.21 raster fix"
arch=('x86_64')
url="https://github.com/OpenPrinting/splix"
license=('GPL-2.0-only')
depends=('libcups' 'cups' 'gcc-libs' 'ghostscript' 'jbigkit')
makedepends=('krb5' 'git' 'flex' 'bison' 'pkgconf' 'cups' 'recode')
optdepends=('print-manager: KDE printer settings'
            'cups-pk-helper: PolicyKit helper for print-manager')
install=splix.install
source=("git+https://github.com/OpenPrinting/splix.git#commit=${_commit}"
        'splix-ldflags.patch'
        'samsung-m2020.usb-quirks')
sha256sums=('SKIP'
            'e262082f1eeb3b2c637c0fd85e17ce3e3455c66730ba78417114ff74d0d78704'
            '80893fbac7419cb7e168e6602aac782599fd7ce64bffa6d5c41fa0accdd4ccd1')

prepare() {
  cd "$_pkgname"
  patch -Np1 -i ../splix-ldflags.patch
  grep -q 'cupsRasterReadPixels(_raster, line, header.cupsBytesPerLine)' src/document.cpp
}

build() {
  cd "$_pkgname"
  CXXFLAGS+=' -fno-strict-aliasing'
  make drv
  make all
}

package() {
  cd "$_pkgname"
  make DESTDIR="$pkgdir" install
  install -Dm644 "$srcdir/samsung-m2020.usb-quirks" \
    "$pkgdir/usr/share/cups/usb/samsung-m2020.usb-quirks"
}
