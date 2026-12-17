# title: PlayStation controller can switch to Xbox mode when a game needs it (pad-mode)
# section: 6. Gaming
# default: on
# after: Switch with the "Controller: Xbox / DualSense" menu entry, or pad-mode xbox / pad-mode dualsense. Every boot starts in DualSense mode.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  need_pkgs inputplumber || return 1
  need_on inputplumber.service || return 1
  same_as "$(F pad-mode)" /usr/local/bin/pad-mode || return
  same_as "$(F pad-mode-toggle.desktop)" /usr/local/share/applications/pad-mode-toggle.desktop || return
  [ -f /etc/inputplumber/devices.d/59-xbox-ps5_ds_gamepad.yaml ] ||
    { echo "the Xbox-mode controller configs aren't written yet (sudo pad-mode setup)"; return 1; }
  id -nG | grep -qw -e wheel -e inputplumber ||
    { echo "you aren't in the wheel group, so switching would ask for a password"; return 1; }
}

apply() {
sudo pacman -S --needed inputplumber
sudo install -Dm755 $R/pad-mode /usr/local/bin/pad-mode
sudo install -Dm644 $R/pad-mode-toggle.desktop /usr/local/share/applications/pad-mode-toggle.desktop
sudo systemctl enable --now inputplumber.service
sudo pad-mode setup
}
