# title: Pad Control: the DSX replacement (lightbar, adaptive triggers, Xbox mode, remaps, gyro, game profiles, panel widget)
# section: 6. Gaming
# default: on
# after: Add the panel widget: right-click the panel, Add Widgets, Pad Control. The app is "Pad Control" in the menu; padctl --help for the terminal.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  need_pkgs python-evdev pyside6 libnotify || return 1
  pacman -Q dualsensectl-git >/dev/null 2>&1 || pacman -Q dualsensectl >/dev/null 2>&1 ||
    { echo "dualsensectl isn't installed"; return 1; }
  same_as "$(F padctld)" /usr/local/lib/pad-control/padctld || return
  same_as "$(F padctl)" /usr/local/bin/padctl || return
  same_as "$(F pad-control)" /usr/local/bin/pad-control || return
  same_as "$(F pad-mode)" /usr/local/bin/pad-mode || return
  same_as "$(F pad-control.desktop)" /usr/local/share/applications/pad-control.desktop || return
  same_as "$(F pad-control.service)" /etc/systemd/system/pad-control.service || return
  same_as "$(F uinput.conf)" /etc/modules-load.d/pad-control.conf || return
  need_on pad-control.service || return 1
  systemctl is-enabled -q inputplumber.service 2>/dev/null &&
    { echo "InputPlumber is on and would fight Pad Control for the controller"; return 1; }
  same_as "$(F plasmoid/contents/ui/main.qml)" ~/.local/share/plasma/plasmoids/org.padcontrol.widget/contents/ui/main.qml || return
  return 0
}

apply() {
@aur dualsensectl-git
sudo pacman -S --needed python-evdev pyside6 libnotify
sudo sh -c 'systemctl disable --now inputplumber.service 2>/dev/null; rm -f /etc/inputplumber/devices.d/59-xbox-*.yaml; true'
sudo install -Dm755 $R/padctld /usr/local/lib/pad-control/padctld
sudo install -Dm755 $R/padctl /usr/local/bin/padctl
sudo install -Dm755 $R/pad-control /usr/local/bin/pad-control
sudo install -Dm755 $R/pad-mode /usr/local/bin/pad-mode
sudo install -Dm644 $R/pad-control.desktop /usr/local/share/applications/pad-control.desktop
sudo install -Dm644 $R/pad-mode-toggle.desktop /usr/local/share/applications/pad-mode-toggle.desktop
sudo install -Dm644 $R/pad-control.service /etc/systemd/system/pad-control.service
sudo install -Dm644 $R/uinput.conf /etc/modules-load.d/pad-control.conf
sudo install -d -m 2775 -g wheel /etc/pad-control
sudo padctl set notify_user $USER
sudo systemctl daemon-reload
sudo systemctl enable --now pad-control.service
kpackagetool6 -t Plasma/Applet -u $R/plasmoid 2>/dev/null || kpackagetool6 -t Plasma/Applet -i $R/plasmoid
}
