# title: Lenovo Fn keys like on Windows (Lenovo Hotkeys): on-screen display for Fn+Q, Fn+R, Fn+Space, Fn+Esc, Fn+F4, Fn+F8, Fn+F10, Caps Lock, Num Lock; Fn+PrtSc, Fn+N, Fn+F9; one calculator for Fn+F12
# section: Lenovo Fn keys and on-screen display
# default: on
# after: Fn+Q shows the power mode, Fn+R switches the screen between its highest and lowest refresh rate, Fn+Space and Fn+Esc show a bubble, Fn+PrtSc takes an area screenshot, Fn+N shows device information, Fn+F9 (Lenovo Smart Key) opens btop. Fn+F4 (mic), Fn+F8 (airplane mode), Caps Lock and Num Lock show their state; Fn+F10 toggles the touchpad. If the keys do nothing until you log out and in once, that's the new device permission taking effect.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  same_as "$(F legion-fn)" /usr/local/bin/legion-fn || return
  same_as "$(F 70-legion-fn-keys.rules)" /etc/udev/rules.d/70-legion-fn-keys.rules || return
  same_as "$(F legion-fn.service)" ~/.config/systemd/user/legion-fn.service || return
  same_as "$(F legion-serial.conf)" /etc/tmpfiles.d/legion-serial.conf || return
  if [ -x /usr/bin/kcalc ]; then
    same_as "$(F kcalc)" /usr/local/bin/kcalc || return
    ! grep -qs 'kcalc-once' ~/.local/share/applications/org.kde.kcalc.desktop || { echo "an earlier KCalc menu-entry fix is still in place"; return 1; }
  fi
  need_user_on legion-fn.service
}

apply() {
sudo install -Dm755 $R/legion-fn /usr/local/bin/legion-fn
sudo install -Dm644 $R/70-legion-fn-keys.rules /etc/udev/rules.d/70-legion-fn-keys.rules
sudo install -Dm644 $R/legion-serial.conf /etc/tmpfiles.d/legion-serial.conf
sudo systemd-tmpfiles --create /etc/tmpfiles.d/legion-serial.conf
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=input --action=change
install -Dm644 $R/legion-fn.service ~/.config/systemd/user/legion-fn.service
systemctl --user daemon-reload
systemctl --user enable legion-fn.service
systemctl --user restart legion-fn.service
sudo install -Dm755 $R/kcalc /usr/local/bin/kcalc
sudo rm -f /usr/local/bin/kcalc-once
! grep -qs 'kcalc-once' ~/.local/share/applications/org.kde.kcalc.desktop || rm -f ~/.local/share/applications/org.kde.kcalc.desktop
kbuildsycoca6 >/dev/null 2>&1
}
