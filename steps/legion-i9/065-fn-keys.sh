# title: Lenovo Fn keys like on Windows (Lenovo Hotkeys): on-screen display for Fn+Q, Fn+R, Fn+Esc, Fn+F4, Fn+F8, Fn+F10, Caps Lock, Num Lock; Fn+PrtSc, Fn+N; Fn+F9 btop and one calculator for Fn+F12 (keyfx)
# section: Lenovo Fn keys and on-screen display
# default: on
# after: Fn+Q shows the power mode, Fn+R switches the screen between its highest and lowest refresh rate, Fn+Esc shows Fn Lock, Fn+F4/F8 show the mic and airplane mode, Fn+F10 toggles the touchpad, Caps Lock and Num Lock show a bubble, Fn+PrtSc takes an area screenshot, Fn+N shows device information. keyfx keeps Fn+Space, Fn+F9 (now btop) and Fn+F11; Fn+F12 is left to Plasma's KCalc shortcut. If the keys do nothing until you log out and in once, that's the new device permission taking effect.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  same_as "$(F legion-fn)" /usr/local/bin/legion-fn || return
  same_as "$(F 70-legion-fn-keys.rules)" /etc/udev/rules.d/70-legion-fn-keys.rules || return
  same_as "$(F legion-fn.service)" ~/.config/systemd/user/legion-fn.service || return
  same_as "$(F legion-serial.conf)" /etc/tmpfiles.d/legion-serial.conf || return
  # keyfx (if installed) owns Fn+F9/F12: btop, and no second calculator next to Plasma's KCalc shortcut
  if [ -f ~/.config/keyfx/config.toml ]; then
    grep -q '^f12 = "off"' ~/.config/keyfx/config.toml || { echo "keyfx and Plasma both open a calculator on Fn+F12"; return 1; }
    grep -q '^f9 = "command:konsole -e btop"' ~/.config/keyfx/config.toml || { echo "Fn+F9 isn't set to btop in keyfx"; return 1; }
  fi
  [ ! -e /usr/local/bin/kcalc ] && [ ! -e /usr/local/bin/kcalc-once ] || { echo "the withdrawn KCalc wrapper is still installed"; return 1; }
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
sudo rm -f /usr/local/bin/kcalc /usr/local/bin/kcalc-once
! grep -qs 'kcalc-once' ~/.local/share/applications/org.kde.kcalc.desktop || rm -f ~/.local/share/applications/org.kde.kcalc.desktop
[ ! -f ~/.config/keyfx/config.toml ] || sed -i -E 's/^f12 = .*/f12 = "off"/; s/^f9 = .*/f9 = "command:konsole -e btop"/' ~/.config/keyfx/config.toml
[ ! -f ~/.config/keyfx/config.toml ] || systemctl --user restart keyfx.service
}
