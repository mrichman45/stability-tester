# Office desktop (Ryzen 7 5700G): Linux guide

| | |
|---|---|
| **Hardware** | Mini-ITX desktop: ASRock B550M-ITX/ac, AMD Ryzen 7 5700G (8 cores, 16 threads) with Radeon graphics, 64 GB RAM, Windows 11 IoT LTSC on the NVMe drive and CachyOS on the Samsung 860 QVO SSD. The board's HDMI port is broken: the three monitors run from DisplayPort through an MST hub |
| **System** | CachyOS, KDE Plasma |
| **Checkup profile** | `office-5700g` in [`machines.json`](../machines.json) |

This computer uses the **fish** shell (the CachyOS default).

> **Placeholders.** Personal details are replaced so this repo can be public:
> `<your-username>` your login name · `<file-dump-ip>` the PC that shares File Dump ·
> `<printer-ip>` the Canon's address. Use your own values when you copy a command.

**What to expect.** An office computer. **WinBoat is where she works**: Microsoft Office, One Calendar,
hearings on escribers.net, the Canon printer and MF Scan Utility all run in Windows inside WinBoat.
Linux around it handles the three monitors (Wallpaper Engine on each), File Dump, printing and updates.
The full step-by-step setup is in the Office Desktop guide; this file holds the parts Checkup sets up
and checks.

---
<a id="set-up-this-laptop-the-guide-s-steps"></a>
## Set up this computer: the guide's steps

Every step below is a file in `steps/office-5700g/`: a test that says whether it's done, and the
commands that do it. **Set up this laptop** runs every step that isn't done, with one password prompt;
steps already done are skipped.

| Step | Guide section | How |
|---|---|---|
| Runs for weeks without a restart (kernel updates don't break it, never sleeps) | 16. Updates and staying stable | automatic |
| WinBoat's Windows can reach File Dump and the printer (Docker kept off the home network's addresses; its logs capped) | 12. WinBoat: where she works | automatic |
| WinBoat with working USB passthrough | 12. WinBoat: where she works | automatic |
| Windows in WinBoat is on the home network too (so MF Scan Utility finds the Canon) | 12. WinBoat: where she works | automatic — once Windows is installed in WinBoat, on wired Ethernet, with the WinBoat app closed |
| Keyboard filter: no more double letters from worn switches, on any keyboard you connect | Keyboards that type letters twice | automatic |

Checkup also checks updates, the LTS kernel, Secure Boot, NTFS tools, DNS and Docker.

---
## 12. WinBoat: where she works

### Docker and the home network

Windows inside WinBoat reaches the home network through this computer, as long as no Docker network
uses the home network's addresses and the firewall lets the traffic through. Checkup pins Docker's
networks to `172.x` in `/etc/docker/daemon.json` and adds the firewall route:

```
sudo ufw route allow from 172.16.0.0/12 to <home-subnet>
docker run --rm alpine nc -zv <file-dump-ip> 445     # "open"
docker run --rm alpine nc -zv <printer-ip> 9100      # "open"
```

### WinBoat and USB passthrough

The same fix as the Legion: `winboat-usb`, `winboat-usb-bake` and a pacman hook that re-applies it
after every WinBoat update. After the step, log out and back in, open WinBoat and install Windows 11
(10 threads, 24 GB RAM, 200 GB disk).

### Windows on the home network (winboat-lan)

Canon's **MF Network Scanner Selector**, which **MF Scan Utility** depends on, only finds scanners by
searching the local network and has no box for an address; Canon says it doesn't work past a router.
Windows inside WinBoat normally sits behind this computer on a private network, so `winboat-lan` gives
Windows a **second network card directly on the home network**, with its own address from the router.
WinBoat keeps its own card, so the app, `\\host.lan\Data` and USB passthrough are unchanged.

How it works: WinBoat's Windows container (dockur) runs `/run/start.sh` before Windows starts.
`winboat-lan setup` mounts its own hook there, creates a macvlan Docker network on the wired network
card, and adds that network to WinBoat's `docker-compose.yml`. The hook makes a macvtap device on it
and hands it to QEMU as a second virtio network card (MAC `02:57:42:4C:41:4E`).

- **Wired Ethernet only** (routers reject the extra card over Wi-Fi). The script stops on Wi-Fi, and
  Checkup skips the step.
- **WinBoat must be closed** while it runs: quit it from the tray icon.
- In Windows, as admin: `Set-NetConnectionProfile -InterfaceAlias "Ethernet 2" -NetworkCategory Private`,
  then tick the MF450 in MF Network Scanner Selector and scan with MF Scan Utility (save to `Z:\`).
- `winboat-lan status` checks it; `winboat-lan undo` puts WinBoat back as it was.
- Linux can't reach Windows on its home-network address (a macvlan limit); WinBoat doesn't use it.
- If a WinBoat update rewrites its settings and the card disappears, Checkup shows the step as not
  done: quit WinBoat and run **Set up this laptop** (or `winboat-lan setup`) again.

---
## 16. Updates and staying stable

### Always on

This computer stays on for weeks at a time, so it's set up to keep working between restarts:

- **kernel-modules-hook** keeps the running kernel's modules after a kernel update. Without it, an
  update deletes them, and anything that loads a module later (a USB stick, WinBoat's network cards)
  fails until a restart. `linux-modules-cleanup.service` removes the kept copies after the next restart.
- **`/etc/modules-load.d/winboat.conf`** loads `macvlan`, `macvtap`, `vhost_net` and `tun` at boot, so
  WinBoat and winboat-lan never need to load them later.
- **Sleep is masked** (`sleep`, `suspend`, `hibernate`, `hybrid-sleep`): the screens still turn off, but
  the computer never sleeps, so File Dump, the printer and WinBoat stay connected.
- **Docker's logs are capped** at 3 × 10 MB per container (`/etc/docker/daemon.json`).
- **fstrim.timer** trims the SSDs weekly.

Restart after a kernel or graphics update when it's convenient (Checkup's "reboot" check says when one
is waiting); everything keeps working until then.

---

<!-- checkup:found:start -->
<!-- checkup:found:end -->

---

<a id="key-debounce"></a>
## Keyboards that type letters twice

A hardware fault: worn or dirty switches register one press twice. The Logitech G613 does it in Windows too, and
a test on 2026-12-22 caught B coming back 30 ms after it was let go. Cleaning the switch (keyboard off, cap off,
compressed air, 20-30 presses) may cure it; otherwise the switch or keyboard needs replacing.

Step `key-debounce` hides it on Linux for **every keyboard that gets plugged in or paired**, with nothing to set
up. A root service takes each one over and types through a virtual keyboard, **NAME (filtered)**. A key that comes
back within 45 ms of being let go counts as a bounce. Presses have no added delay, held keys stay held, and
Shift, Ctrl, Alt and Meta aren't filtered. It has no network access and logs only totals per key. If it stops, the
keyboards type unfiltered.

Left alone on purpose:

- a laptop's own keyboard, so the touchpad keeps ignoring your palm while typing. Add `--builtin` to `ExecStart` if
  it ever starts doubling
- security keys and barcode scanners, which really type the same character twice within milliseconds. Skip
  another device with `--skip NAME`

A letter still doubles: `sudo systemctl kill -s USR1 key-debounce`, then `journalctl -u key-debounce -n 20` shows what
was dropped and which quick repeats (under 130 ms) were kept; raise the limit with `--ms 60`. Off:
`sudo systemctl disable --now key-debounce`. Plasma's **Bounce keys** doesn't suit this: it measures from one press to
the next, including the time the key is held, so a setting that catches the bounce also swallows real double letters.

One key still doubles because its switch is far gone (the G613's B also repeated after 68-120 ms, as slow as a real
double tap): give that key a longer limit with `--key B=125`, in a drop-in so Checkup's file stays as it is
(`/etc/systemd/system/key-debounce.service.d/keys.conf`). Repeats between 45 and
125 ms are then checked against the spelling dictionaries (`hunspell-en_us`, `hunspell-es_any`, `hunspell-he`):
"rabbit" keeps its bb, "bbird" becomes bird. In passwords and codes a quick "bb" becomes one b, so tap it slowly
there. Digits never get a longer limit, so the 77 in "177" stays.

---

## Fix log

Entries below are added automatically by Checkup when a problem it found has been fixed.

<!-- checkup:fix-log -->
