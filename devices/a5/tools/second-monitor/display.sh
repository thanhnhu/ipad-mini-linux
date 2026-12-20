#!/bin/sh
# iPad as a second monitor: stream a PC's UltraVNC server to the framebuffer, with
# the kernel console, the log and the on-screen keyboard out of the way.
#
# Runs ON the iPad, in Linux (Alpine: apk add fbvnc).  Everything it changes is
# put back when it exits.
#
#   display.sh PC_IP [seconds]      seconds 0 (default) = until stopped
#
# The picture is the top-left 768x1024 of the PC's desktop: see README-p107ap.md
# for how the virtual monitor is placed so that this is exactly that monitor.
PC=${1:?usage: display.sh PC_IP [seconds]}; T=${2:-0}
KBPID=$(pidof fbkeyboard); KB=""
[ -n "$KBPID" ] && KB=$(tr '\0' ' ' < /proc/$KBPID/cmdline)
PRINTK=$(cat /proc/sys/kernel/printk)
restore() {
    echo 1 > /sys/class/vtconsole/vtcon1/bind 2>/dev/null
    echo "$PRINTK" > /proc/sys/kernel/printk 2>/dev/null
    if [ -n "$KB" ] && [ -z "$(pidof fbkeyboard)" ]; then ( $KB >/dev/null 2>&1 & ); fi
}
trap restore EXIT INT TERM
echo 0 > /sys/class/vtconsole/vtcon1/bind          # fbcon off the framebuffer
echo "1 1 1 1" > /proc/sys/kernel/printk           # no log on the screen
[ -n "$KBPID" ] && kill -9 $KBPID 2>/dev/null      # SIGTERM does not stop it
dd if=/dev/zero of=/dev/fb0 bs=3072 count=1024 2>/dev/null   # 768x1024x4, black
if [ "$T" -gt 0 ]; then timeout "$T" fbvnc -e 16 "$PC" 5900 >/dev/null 2>&1
else fbvnc -e 16 "$PC" 5900 >/dev/null 2>&1; fi
