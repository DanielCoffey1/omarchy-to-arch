pkgname=omarchy-hyprland-titlebars
pkgver=0.7.4
pkgrel=2
pkgdesc="Floating window titlebars rebuilt for Arch Hyprland"
arch=(x86_64)
url=https://github.com/omacom/omarchy-hyprland-titlebars
license=(MIT GPL-3.0-only)
depends=(glibc libgcc libstdc++ hyprlang hyprutils hyprland libhyprgraphics.so)
makedepends=(cmake)
options=(!debug)
build() {
  cd "$startdir"
  cmake -B build -DCMAKE_BUILD_TYPE=Release
  cmake --build build -j5
}
package() {
  cd "$startdir"
  DESTDIR="$pkgdir" cmake --install build --prefix /usr
  install -Dm644 LICENSE LICENSE.MIT -t "$pkgdir/usr/share/licenses/$pkgname"
}
