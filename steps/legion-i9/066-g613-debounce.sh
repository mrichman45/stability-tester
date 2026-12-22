# title: Logitech G613: stop worn switches typing letters twice (filters only that keyboard)
# section: Logitech G613 typing letters twice
# when: grep -qs G613 /sys/class/input/event*/device/name || [ -e /usr/local/bin/g613-debounce ]
# default: on
# after: The G613 now types through a virtual keyboard, "G613 Keyboard (filtered)"; the laptop's own keyboard isn't touched. To go back: sudo systemctl disable --now g613-debounce. If you turned on Plasma's Bounce keys for this, turn it off (System Settings, Accessibility, Keyboard Filters).
. "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

check() {
  same_as "$(F g613-debounce)" /usr/local/bin/g613-debounce || return
  same_as "$(F g613-debounce.service)" /etc/systemd/system/g613-debounce.service || return
  need_on g613-debounce.service
}

apply() {
sudo install -Dm755 $R/g613-debounce /usr/local/bin/g613-debounce
sudo install -Dm644 $R/g613-debounce.service /etc/systemd/system/g613-debounce.service
sudo systemctl daemon-reload
sudo systemctl enable g613-debounce.service
sudo systemctl restart g613-debounce.service
}
