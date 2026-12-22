# title: Laptop Control: the Lenovo Vantage replacement (power modes, full-speed fans, charging, overdrive, key locks, touchpad, graphics mode, camera switch, RTX HDMI audio, keyboard filter, Lenovo keys, panel widget); removes the old Vantage and its GPU patch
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
  # the camera switch, RTX HDMI audio, keyboard filter and Lenovo keys used to be Checkup steps of their own
  [ -e /usr/lib/laptop-control/laptop-control-job ] || { echo "this Laptop Control is too old for the Legion extras (needs 0.4.0)"; return 1; }
  [ -e /var/lib/laptop-control/legion-transferred ] && [ ! -e /usr/local/bin/legion-fn ] && [ ! -e /usr/local/bin/webcam ] && [ ! -e /etc/systemd/system/key-debounce.service ] ||
    { echo "the camera switch, keyboard filter and Lenovo keys haven't moved into Laptop Control yet"; return 1; }
  [ ! -e /usr/lib/vantage ] && [ ! -e /usr/local/sbin/vantage-gpu-patch ] || { echo "the old Lenovo Vantage is still installed"; return 1; }
  [ ! -e /usr/local/bin/legion-system ] || grep -q laptop-control/fan-full /usr/local/bin/legion-system ||
    { echo "legion-system doesn't know about Laptop Control's full-speed fans yet"; return 1; }
}

# legion-system is patched in place, so changes made to it on this laptop are kept
apply() {
if [ -d ~/.local/src/laptop-control/.git ]; then git -C ~/.local/src/laptop-control pull --ff-only; else git clone https://github.com/mrichman45/laptop-control ~/.local/src/laptop-control; fi
cd ~/.local/src/laptop-control && makepkg -f --noconfirm
sudo sh -c 'pacman -U --noconfirm "$(ls -t $HOME/.local/src/laptop-control/laptop-control-*.pkg.tar.zst | head -1)"'
sudo systemctl daemon-reload
sudo systemctl enable laptop-control.service
sudo systemctl restart laptop-control.service
laptopctl transfer
sudo laptopctl remove-vantage
sudo sh -c '[ ! -e /usr/local/bin/legion-system ] || grep -q laptop-control/fan-full /usr/local/bin/legion-system || patch -N -r - /usr/local/bin/legion-system $R/legion-system.patch'
sudo systemctl try-restart legion-system.service
}
