#!/system/bin/sh
# Re-apply the engine's STRONG spoof flags to every pif file it reads, then
# restart the Play Integrity consumers so the change takes effect immediately.
# Called from the WebUI right after the spoofProps toggle is flipped so the user
# doesn't have to press Action or wait for the hourly refresh.

case "$0" in
    */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   MODPATH="$PWD" ;;
esac
[ -z "$MODPATH" ] && MODPATH="$PWD"
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"

BB=""
for bb in /data/adb/ksu/bin/busybox /data/adb/magisk/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox "$(command -v busybox 2>/dev/null)"; do
    [ -n "$bb" ] && [ -x "$bb" ] && BB="$bb" && break
done
SED_I="sed -i"
[ -n "$BB" ] && SED_I="$BB sed -i"
export MODPATH CONFIG_DIR SED_I

[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh"
[ -f "$MODPATH/engine.sh" ] || { echo "ERR: engine.sh missing"; exit 1; }
. "$MODPATH/engine.sh"

engine_enforce_spoof
if command -v as_killpi >/dev/null 2>&1; then
    as_killpi
else
    am force-stop com.android.vending >/dev/null 2>&1
    am kill com.google.android.gms >/dev/null 2>&1
    killall -9 com.google.android.gms.unstable com.android.vending com.android.vending:background com.android.vending:quick_launch >/dev/null 2>&1
fi
echo "OK"
