# title: Legion Control: the Lenovo Vantage replacement (power modes, full-speed fans, charging, overdrive, key locks, touchpad, graphics mode, panel widget); removes the old Vantage and its GPU patch
# section: Legion Control (the Lenovo Vantage replacement)
# default: on
# after: Add the panel widget: right-click the panel, Add Widgets, Legion Control. The menu entry "Legion Control" opens the settings; legionctl --help for the terminal.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

# Legion Control lives in its own repo (github.com/mrichman45/legion-control); this step builds and installs it.
SRC=$HOME/.local/src/legion-control

check() {
  pacman -Q legion-control >/dev/null 2>&1 || { echo "Legion Control isn't installed"; return 1; }
  if [ -f "$SRC/PKGBUILD" ]; then
    local want have
    want=$(bash -c '. "$1/PKGBUILD"; echo "$pkgver-$pkgrel"' _ "$SRC")
    have=$(pacman -Q legion-control | cut -d' ' -f2)
    [ "$want" = "$have" ] || { echo "installed $have, the checkout has $want"; return 1; }
  fi
  need_on legion-control.service || return 1
  [ ! -e /usr/lib/vantage ] && [ ! -e /usr/local/sbin/vantage-gpu-patch ] || { echo "the old Lenovo Vantage is still installed"; return 1; }
  [ ! -e /usr/local/bin/legion-system ] || grep -q legion-control/fan-full /usr/local/bin/legion-system ||
    { echo "legion-system doesn't know about Legion Control's full-speed fans yet"; return 1; }
}

# legion-system is patched in place, so changes made to it on this laptop are kept
apply() {
if [ -d ~/.local/src/legion-control/.git ]; then git -C ~/.local/src/legion-control pull --ff-only; else git clone https://github.com/mrichman45/legion-control ~/.local/src/legion-control; fi
cd ~/.local/src/legion-control && makepkg -f --noconfirm
sudo sh -c 'pacman -U --noconfirm "$(ls -t $HOME/.local/src/legion-control/legion-control-*.pkg.tar.zst | head -1)"'
sudo systemctl daemon-reload
sudo systemctl enable --now legion-control.service
sudo legionctl remove-vantage
sudo sh -c '[ ! -e /usr/local/bin/legion-system ] || grep -q legion-control/fan-full /usr/local/bin/legion-system || patch -N -r - /usr/local/bin/legion-system $R/legion-system.patch'
sudo systemctl try-restart legion-system.service
}
