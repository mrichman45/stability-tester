# title: Windows in WinBoat is on the home network too (so MF Scan Utility finds the Canon)
# section: 12. WinBoat: where she works
# default: on
# when: c=${XDG_DATA_HOME:-$HOME/.local/share}/winboat-app/docker-compose.yml; d=$(ip -4 route show default | awk '{for(i=1;i<NF;i++) if($i=="dev"){print $(i+1); exit}}'); [ -f "$c" ] && [ -n "$d" ] && [ ! -d "/sys/class/net/$d/wireless" ]
# after: In Windows (Terminal as admin): Set-NetConnectionProfile -InterfaceAlias "Ethernet 2" -NetworkCategory Private. Then tick the MF450 in MF Network Scanner Selector and scan a page with MF Scan Utility.
# manual: Quit WinBoat (tray icon, Quit), then run: winboat-lan setup
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  need_pkgs python-yaml || return 1
  same_as "$(F winboat-lan)" /usr/local/bin/winboat-lan || return
  local c=${XDG_DATA_HOME:-$HOME/.local/share}/winboat-app/docker-compose.yml
  grep -q 'winboat-lan-hook.sh:/run/start.sh' "$c" ||
    { echo "Windows has no home-network card yet (quit WinBoat, then Set up this laptop)"; return 1; }
  docker network inspect winboat-lan >/dev/null 2>&1 || { echo "the winboat-lan Docker network is missing"; return 1; }
}

apply() {
sudo pacman -S --needed python-yaml
sudo install -Dm755 $R/winboat-lan /usr/local/bin/winboat-lan
winboat-lan setup
}
