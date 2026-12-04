---
name: fix-desktop-auto-resume
description: Use when the laptop wakes itself from suspend unexpectedly (often in the morning) on uzer-Latitude-5420 (Dell Latitude 5420, Ubuntu 24.04, s2idle-only), while docked/connected to the external monitor over USB(-C). Covers how to find the wake time and source from the journal, the confirmed root cause (a USB keyboard on the monitor's hub armed as a wake source), the applied fix (udev rule disabling keyboard wake while keeping the mouse as a wake source), and the still-unproven EC/USB-C-PD power wakes to check if it recurs.
version: 1.0.0
allowed-tools: Bash, Read
---

# Laptop resuming itself from suspend (Dell Latitude 5420, Ubuntu 24.04)

Machine: uzer-Latitude-5420, Dell Latitude 5420. `s2idle`-only suspend
(Modern Standby; `cat /sys/power/mem_sleep` → `[s2idle]`, no `deep`/S3).
Normally docked/connected to an external monitor; peripherals (keyboard,
mouse, Logitech Brio 500 webcam) hang off the **monitor's built-in USB hub**,
which connects to the laptop over one USB cable. This is the laptop that also
has the USB-C PD quirk (see [[fix_desktop_usbc_pd_cpu_throttle]]).

## Symptom

Laptop wakes from suspend on its own, with nobody touching it — frequently in
the **morning**. First reported 2026-12-04 (woke 06:30 after suspending the
previous night at 22:25).

## TL;DR of the fix that was applied (2026-12-04)

The USB keyboard was the only armed USB wake source and was waking the box.
Fixed by a persistent udev rule: **keyboard wake disabled, mouse wake enabled**
(user wanted to still wake the laptop by nudging the mouse, without opening the
lid). Confirmed working by the user: keyboard no longer wakes it, mouse does.

File: `/etc/udev/rules.d/90-usb-wakeup.rules`
```
# Keyboard (SEMICO) must NOT wake the laptop — source of spurious morning wake-ups
# via the monitor's USB hub on uzer-Latitude-5420.
ACTION=="add|change", SUBSYSTEM=="usb", ATTR{idVendor}=="1a2c", ATTR{idProduct}=="4094", ATTR{power/wakeup}="disabled"
# Logitech wireless mouse receiver MAY wake the laptop (wake without raising the lid).
ACTION=="add|change", SUBSYSTEM=="usb", ATTR{idVendor}=="046d", ATTR{idProduct}=="c542", ATTR{power/wakeup}="enabled"
```
Apply without replug:
```bash
echo disabled | sudo tee /sys/bus/usb/devices/<kbd>/power/wakeup
echo enabled  | sudo tee /sys/bus/usb/devices/<mouse>/power/wakeup
sudo udevadm control --reload-rules
```
(Device paths like `3-1.3` change across replug — the udev rule keys on
vendor:product so it survives; the `tee` is only for taking effect immediately.)

---

## How to investigate (reusable playbook)

### 1. When did it resume, and when had it suspended?
```bash
journalctl -b 0 --no-pager | grep -iE "PM: suspend (exit|entry)|wake event" | tail -30
```
`PM: suspend entry (s2idle)` = went to sleep; `PM: suspend exit` = woke.

### 2. What woke it — look at the exact resume second
```bash
journalctl -b 0 --no-pager --since "YYYY-MM-DD HH:MM:00" --until "YYYY-MM-DD HH:MM:59" \
  | grep -iE "suspend exit|wake|lid|button| usb |xhci|PM:|acpi|bluetoothd|sleep:|hub"
```
Read the lines **at the same second** as `PM: suspend exit`:
- `systemd-logind: Lid opened.` → you (or someone) opened the lid. Legit.
- `usb N-x: reset ... using xhci_hcd` / `usb N-x: USB disconnect` → the monitor's
  USB hub re-enumerated / lost power. Often a *consequence* of resume, not
  necessarily the cause — don't over-trust it.
- `gnome-shell ... Power Button: client bug: event processing lagging behind` →
  **red herring.** This is just post-resume input backlog on this machine, NOT a
  power-button press. Do not conclude "power button" from this line.
- Only `ACPI: EC: interrupt blocked/unblocked` + `PM: suspend exit`, nothing else
  → an **EC-only wake** the kernel cannot attribute (see "unsolved" below).

### 3. Which devices are even allowed to wake the machine?
```bash
# ACPI-level wake sources (controllers, lid, power button):
grep -i enabled /proc/acpi/wakeup
# USB devices armed as wake sources:
for f in /sys/bus/usb/devices/*/power/wakeup; do
  [ "$(cat "$f" 2>/dev/null)" = enabled ] && { d=$(dirname $(dirname "$f"));
    echo "$(basename $d): $(cat $d/manufacturer 2>/dev/null) $(cat $d/product 2>/dev/null)"; }
done
# Was a timed RTC alarm set? (empty = no scheduled wake)
cat /sys/class/rtc/rtc0/wakealarm
```
`XHCI ... S0 *enabled pci:0000:00:14.0` = the USB controller can wake from
s2idle. That's the gate; the actual trigger is whichever downstream USB device
has `power/wakeup=enabled`.

### 4. Is it a scheduled/RTC wake, or environmental?
Pull every early-morning resume over ~30 days and look at the clock times:
```bash
journalctl --no-pager --since "30 days ago" | grep "PM: suspend exit" \
  | awk '{h=substr($3,1,2)+0; if(h<11) print}'
```
Same minute every day → RTC/cron/systemd timer. **Scattered** times → it's
environmental (monitor/USB/power), not a timer. (On 2026-12-04 the times
ranged 02:41–10:27 with no fixed minute, and `rtc0/wakealarm` was empty →
ruled out a scheduled wake.)

---

## Full investigation log (2026-12-04)

Topology of the monitor's USB hub (`Bus 003`):
```
Bus 003 → 3-1   Realtek "Generic 5-Port USB 2.1 Hub"  (0bda:5411)  wakeup=disabled
            ├─ 3-1.2  Logitech Brio 500 webcam+mic     (046d:0943)  not a wake source
            ├─ 3-1.3  SEMICO USB Keyboard              (1a2c:4094)  wakeup=ENABLED  ← culprit
            └─ 3-1.4  Logitech Wireless mouse receiver (046d:c542)  wakeup=disabled
```

Findings:
1. The **keyboard (`1a2c:4094`) was the only armed USB wake source.** Combined
   with `XHCI` armed for S0, a spurious HID report (or a bumped key) from it
   wakes the laptop out of s2idle.
2. The Brio webcam re-enumerating (`3-1.2 reset ... xhci_hcd`) and the hub
   disconnecting showed up at several morning resumes, but the Brio's
   `power/wakeup` was empty and the hub's was `disabled` — so those were most
   likely **symptoms of the resume, not the cause.** The armed keyboard is the
   real trigger.
3. **Not** a timer: 30-day morning-resume times scattered 02:41→10:27, no RTC
   alarm set.
4. Classification of each morning resume examined:
   - Lid opened (legit): e.g. Nov 14 06:28, and the lid-open tail of Nov 26.
   - Monitor hub reset/disconnect at resume second: Nov 07/15/22/28/29, Dec 04.
   - **EC-only, unattributable:** Nov 19 04:26, Nov 21 10:17, Nov 25 02:41 —
     only `ACPI: EC` + `suspend exit`, no lid/USB/button line.

Fix chosen with the user: keep the mouse as a lid-free wake button, kill the
keyboard wake. Applied the udev rule above + live `tee`. Verified: keyboard
dead as a wake source, mouse resumes the laptop.

Why the hub was left at `wakeup=disabled`: hubs forward a downstream device's
remote-wakeup resume signaling in hardware regardless of their own
`power/wakeup` setting, so the mouse can still wake the host **without**
re-arming the hub's own connect/disconnect events (which would reopen the
monitor-power-cycle wake path). Confirmed empirically — mouse wake works with
the hub left disabled.

---

## If it still happens (the unsolved part)

If mornings still wake the laptop *after* this fix, it's almost certainly the
**EC-only / USB-C PD power-state** path, not USB HID:

- Re-run step 2 for the new resume second. If you again see only
  `ACPI: EC: interrupt ...` + `PM: suspend exit` (no lid, no USB, no button),
  it's an EC wake the kernel won't name.
- Most likely trigger on this machine: the monitor changing the **USB-C power
  delivery / charging state** in the morning (monitor leaving standby re-powers
  the dock), which the Embedded Controller reports as a wake. This is the same
  subsystem as [[fix_desktop_usbc_pd_cpu_throttle]].
- Levers to try next (not yet applied, so not proven):
  - Set the monitor so it does **not** cut USB / USB-C power in standby
    (monitor OSD: "USB power in standby" / "DisplayPort/USB-C wake" type setting).
  - Disable the relevant ACPI wake GPE. Identify it via
    `grep -i enabled /proc/acpi/wakeup` and watch
    `/sys/firmware/acpi/interrupts/` counters across a suspend/resume to see
    which GPE fired; then `echo disable | sudo tee /sys/firmware/acpi/interrupts/gpeNN`
    (make persistent with a systemd unit if it helps — GPE toggles don't survive reboot).
  - As a blunt last resort, disable `XHCI` ACPI wake entirely
    (`echo XHCI | sudo tee /proc/acpi/wakeup`) — but that also kills the mouse
    wake the user wants, so only if the EC path turns out to route through XHCI.

## Related
- [[fix_desktop_usbc_pd_cpu_throttle]] — USB-C PD quirk on the same machine.
- `fix-desktop-resume-lag` skill — the *lag after* resume (different problem).
- `bluetooth-resume-fix` skill — BT radio lost across resume (different problem).
