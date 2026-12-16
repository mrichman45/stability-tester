# title: WinBoat's Windows can reach File Dump and the printer (Docker kept off the home network's addresses; its logs capped)
# section: 12. WinBoat: where she works
# default: on
# check-as: root
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  need_pkgs docker docker-compose || return 1
  same_as "$(F daemon.json)" /etc/docker/daemon.json || return
  if command -v ufw >/dev/null && ufw status 2>/dev/null | grep -q '^Status: active'; then
    ufw status | grep -Eq "^$LAN_SUBNET +ALLOW FWD +172\.16\.0\.0/12" ||
      { echo "the firewall doesn't let WinBoat reach the home network"; return 1; }
  fi
}

apply() {
sudo pacman -S --needed docker docker-compose
sudo install -Dm644 $R/daemon.json /etc/docker/daemon.json
sudo systemctl enable docker.service
sudo systemctl restart docker.service
sudo usermod -aG docker $USER
sudo sh -c 'command -v ufw >/dev/null || exit 0; ufw route allow from 172.16.0.0/12 to $LAN_SUBNET; ufw reload'
}
