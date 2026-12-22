# title: Laptop Control: the Lenovo Vantage replacement (power modes, full-speed fans, charging, overdrive, key locks, touchpad, graphics mode, camera switch, RTX HDMI audio, keyboard filter, Lenovo keys, keyboard lighting, panel widget) and the Legion services (legion-system, legion-session, GPU tools); removes the old Vantage and its GPU patch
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
  # legion-system, legion-session, the GPU tools, the camera switch, RTX HDMI audio, the keyboard filter and the Lenovo keys
  [ -e /usr/lib/laptop-control/legion/legion-system ] || { echo "this Laptop Control is too old for the Legion services (needs 0.6.0)"; return 1; }
  [ -e /usr/lib/laptop-control/legion/keyboard-light ] || { echo "this Laptop Control is too old for the keyboard lighting (needs 0.7.0)"; return 1; }
  local f left=()
  for f in /usr/local/bin/{legion-system,legion-power,legion-fn,webcam} /etc/systemd/system/{legion-system,key-debounce}.service \
           /etc/pacman.d/hooks/90-legion-reload.hook ~/.local/bin/legion-session ~/.config/systemd/user/legion-session.service \
           ~/.local/bin/keyfx /etc/udev/rules.d/71-keyfx-keyboard.rules; do
    [ ! -e "$f" ] || left+=("$(basename "$f")")
  done
  [ -e /var/lib/laptop-control/legion-system-transferred ] && [ -e ~/.local/state/laptop-control/session-transferred ] &&
    [ -e ~/.local/state/laptop-control/light-transferred ] && [ ${#left[@]} -eq 0 ] ||
    { echo "not moved into Laptop Control yet: ${left[*]:-the Legion services}"; return 1; }
  [ ! -e /usr/lib/vantage ] && [ ! -e /usr/local/sbin/vantage-gpu-patch ] || { echo "the old Lenovo Vantage is still installed"; return 1; }
}

apply() {
if [ -d ~/.local/src/laptop-control/.git ]; then git -C ~/.local/src/laptop-control pull --ff-only; else git clone https://github.com/mrichman45/laptop-control ~/.local/src/laptop-control; fi
cd ~/.local/src/laptop-control && makepkg -f --noconfirm
sudo sh -c 'pacman -U --noconfirm "$(ls -t $HOME/.local/src/laptop-control/laptop-control-*.pkg.tar.zst | head -1)"'
sudo systemctl daemon-reload
sudo systemctl enable laptop-control.service
sudo systemctl restart laptop-control.service
laptopctl transfer
sudo laptopctl remove-vantage
}
