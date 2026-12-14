#!/system/bin/sh
# Nobi_Integrity_Fix — profile_ctl.sh
# Online Pixel Canary Profile Controller & Selector
# Author: NavajyotiBayan

case "$0" in
    */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   MODPATH="$PWD" ;;
esac
[ -z "$MODPATH" ] && MODPATH="$PWD"
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"

case "$1" in
    online_list)
        if [ -f "$MODPATH/beta_pif.sh" ]; then
            exec sh "$MODPATH/beta_pif.sh" list
        fi
        echo "ERR: beta_pif.sh missing"
        exit 1
        ;;

    online_get)
        CODE="$2"
        if [ -f "$MODPATH/beta_pif.sh" ]; then
            NOBI_NO_KILLPI=1 sh "$MODPATH/beta_pif.sh" get "$CODE"
            RC=$?
            if [ $RC -eq 0 ]; then
                if [ -f "$MODPATH/clean_gms.sh" ]; then
                    sh "$MODPATH/clean_gms.sh" >/dev/null 2>&1
                elif [ -f "$MODPATH/as_store.sh" ]; then
                    ( . "$MODPATH/as_store.sh" 2>/dev/null; command -v as_killpi >/dev/null 2>&1 && as_killpi ) >/dev/null 2>&1
                fi
            fi
            exit $RC
        fi
        echo "ERR: beta_pif.sh missing"
        exit 1
        ;;

    *)
        echo "Usage: profile_ctl.sh {online_list|online_get <code>}"
        exit 1
        ;;
esac
