# title: WinBoat with working USB passthrough
# section: 12. WinBoat: where she works
# default: on
# check-as: root
# after: Log out and back in, then open WinBoat and install Windows 11 (10 threads, 24 GB RAM). Office, One Calendar, File Dump (Z:) and the Canon are set up inside Windows: see the guide.
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  need_pkgs winboat freerdp socat usbutils libnotify || return 1
  need_files /usr/local/bin/winboat-usb /etc/sudoers.d/winboat-usb /usr/local/bin/winboat-usb-bake /etc/pacman.d/hooks/90-winboat-usb-bake.hook
}

apply() {
sudo pacman -S --needed winboat freerdp socat usbutils libnotify
sudo install -Dm755 $R/winboat-usb /usr/local/bin/winboat-usb
sudo visudo -cf $R/sudoers && install -Dm440 $R/sudoers /etc/sudoers.d/winboat-usb
sudo install -Dm755 $R/winboat-usb-bake /usr/local/bin/winboat-usb-bake
sudo rm -f /etc/pacman.d/hooks/90-winboat-usb-id.hook
sudo install -Dm644 $R/90-winboat-usb-bake.hook /etc/pacman.d/hooks/90-winboat-usb-bake.hook
sudo /usr/local/bin/winboat-usb-bake
}
