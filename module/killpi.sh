#!/system/bin/sh
# Nobi_Integrity_Fix — killpi.sh (v1.0.2)
# Replaced with clean_gms.sh wrapper for deep DroidGuard cache purge.

case "$0" in
    */*) DIR=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   DIR="$PWD" ;;
esac

if [ -f "$DIR/clean_gms.sh" ]; then
    exec sh "$DIR/clean_gms.sh" "$@"
fi

if [ "$USER" != "root" ] && [ "$(id -u 2>/dev/null)" != "0" ] && [ "$(whoami 2>/dev/null)" != "root" ]; then
    echo "killpi: need root permissions"
    exit 1
fi

killall -9 com.google.android.gms.unstable >/dev/null 2>&1
killall -9 com.google.android.gms >/dev/null 2>&1
killall -9 com.android.vending >/dev/null 2>&1
exit 0
