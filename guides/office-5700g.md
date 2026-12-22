# Office desktop (Ryzen 7 5700G): Linux guide

| | |
|---|---|
| **Hardware** | Mini-ITX desktop: ASRock B550M-ITX/ac, AMD Ryzen 7 5700G (8 cores, 16 threads) with Radeon graphics, 64 GB RAM, Windows 11 IoT LTSC on the NVMe drive and CachyOS on the Samsung 860 QVO SSD. The board's HDMI port is broken: the three monitors run from DisplayPort through an MST hub |
| **System** | CachyOS, KDE Plasma |
| **Checkup profile** | `office-5700g` in [`machines.json`](../machines.json) |

This computer uses the **fish** shell (the CachyOS default).

> **Placeholders.** Personal details are replaced so this repo can be public:
> `<your-username>` your login name. Use your own when you copy a command.

**What to expect.** An office computer: documents, a calendar (Calvista), hearings on escribers.net in the
browser, and printing and scanning on the Canon (Scanwright).
CachyOS handles the three monitors (Wallpaper Engine on each), File Dump, printing and updates.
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
| Restarts by itself after a freeze or crash; drive warnings and monthly data check | Very high uptime | automatic |
| Shuts down cleanly before the UPS battery runs out | Very high uptime | automatic — only when a UPS is connected by USB |
| Keyboard filter: no more double letters from worn switches, on any keyboard you connect | Keyboards that type letters twice | automatic |

Checkup also checks updates, the LTS kernel, Secure Boot, NTFS tools and DNS.

---
## 16. Updates and staying stable

### Always on

This computer stays on for weeks at a time, so it's set up to keep working between restarts:

- **kernel-modules-hook** keeps the running kernel's modules after a kernel update. Without it, an
  update deletes them, and anything that loads a module later (a USB stick, for example)
  fails until a restart. `linux-modules-cleanup.service` removes the kept copies after the next restart.
- **Sleep is masked** (`sleep`, `suspend`, `hibernate`, `hybrid-sleep`): the screens still turn off, but
  the computer never sleeps, so File Dump and the printer stay connected.
- **fstrim.timer** trims the SSDs weekly.

### Very high uptime

The Office Desktop guide has the full list, including what Checkup can't do: the BIOS settings (**Restore on
AC/Power Loss: Power On**, **Power Supply Idle Control: Typical Current Idle**, memory at 3200), the UPS itself
and the monthly planned restart. Checkup does these parts:

- **`self-recovery`** loads the board's watchdog (`sp5100_tco`, which CachyOS blacklists) and has systemd feed it.
  If Linux stops answering for 60 seconds, the board restarts the computer; a kernel crash restarts it after 10.
  It also turns on drive warnings and the monthly scrub. Check: `sudo wdctl` and
  `systemctl show -p WatchdogDevice`.
- **`ups-shutdown`** (only with a UPS on USB) shuts down at 20% battery instead of about 2%.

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
