# title: Laptop Control: the Lenovo Vantage replacement (power modes, charge limit, USB charging, Fn lock, panel widget); removes the old Vantage if it's there
# section: Laptop Control (the Lenovo Vantage replacement)
# default: on
# after: Add the panel widget: right-click the panel, Add Widgets, Laptop Control. The menu entry "Laptop Control" opens the settings; laptopctl --help for the terminal.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

# Laptop Control lives in its own repo (github.com/mrichman45/laptop-control); this step builds and installs it.
SRC=$HOME/.local/src/laptop-control

check() {
  pacman -Q laptop-control >/dev/null 2>&1 || { echo "Laptop Control isn't installed"; return 1; }
  if [ -f "$SRC/PKGBUILD" ]; then
    local want have
    want=$(bash -c '. "$1/PKGBUILD"; echo "$pkgver-$pkgrel"' _ "$SRC")
    have=$(pacman -Q laptop-control | cut -d' ' -f2)
    [ "$want" = "$have" ] || { echo "installed $have, the checkout has $want"; return 1; }
  fi
  need_on laptop-control.service || return 1
  [ ! -e /usr/lib/vantage ] && [ ! -e /usr/local/sbin/vantage-gpu-patch ] || { echo "the old Lenovo Vantage is still installed"; return 1; }
}

apply() {
if [ -d ~/.local/src/laptop-control/.git ]; then git -C ~/.local/src/laptop-control pull --ff-only; else git clone https://github.com/mrichman45/laptop-control ~/.local/src/laptop-control; fi
cd ~/.local/src/laptop-control && makepkg -f --noconfirm
sudo sh -c 'pacman -U --noconfirm "$(ls -t $HOME/.local/src/laptop-control/laptop-control-*.pkg.tar.zst | head -1)"'
sudo systemctl daemon-reload
sudo systemctl enable --now laptop-control.service
sudo laptopctl remove-vantage
}
