#!/system/bin/sh
# Nobi_Integrity_Fix — profile_ctl.sh
# Multi-Device Profile Catalog Controller & Selector
# Author: NavajyotiBayan

case "$0" in
    */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   MODPATH="$PWD" ;;
esac
[ -z "$MODPATH" ] && MODPATH="$PWD"
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
PROFILES_DIR="$MODPATH/profiles"

case "$1" in
    list)
        ACTIVE_MODEL=$(sed -n 's/^pif_model=//p' "$CONFIG_DIR/nobi/state" 2>/dev/null | head -1)
        ACTIVE_NAME=$(sed -n 's/^pif_name=//p' "$CONFIG_DIR/nobi/state" 2>/dev/null | head -1)
        _esc() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
        _items=""
        if [ -d "$PROFILES_DIR" ]; then
            for _f in "$PROFILES_DIR"/*.pif.prop; do
                [ -s "$_f" ] || continue
                _id="${_f##*/}"; _id="${_id%.pif.prop}"
                _mdl=$(grep -m1 '^MODEL=' "$_f" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
                _mfg=$(grep -m1 '^MANUFACTURER=' "$_f" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
                _dev=$(grep -m1 '^DEVICE=' "$_f" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
                _patch=$(grep -m1 '^SECURITY_PATCH=' "$_f" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
                _entry=$(printf '{"id":"%s","file":"%s","model":"%s","manufacturer":"%s","device":"%s","patch":"%s"}' \
                    "$(_esc "$_id")" "$(_esc "$_f")" "$(_esc "$_mdl")" "$(_esc "$_mfg")" "$(_esc "$_dev")" "$(_esc "$_patch")")
                _items="${_items:+${_items},}${_entry}"
            done
        fi
        printf '{"active":"%s","active_name":"%s","profiles":[%s]}\n' "$(_esc "$ACTIVE_MODEL")" "$(_esc "$ACTIVE_NAME")" "$_items"
        exit 0
        ;;

    apply)
        TARGET_FILE="$2"
        [ -n "$TARGET_FILE" ] || { echo "ERR: No profile specified"; exit 1; }
        
        if [ -f "$TARGET_FILE" ]; then
            PROP_PATH="$TARGET_FILE"
        else
            echo "ERR: Profile not found: $TARGET_FILE"
            exit 1
        fi

        # Import profile (defer recycle to clean_gms.sh below to avoid double-killing GMS)
        if [ -f "$MODPATH/import_pif.sh" ]; then
            NOBI_NO_KILLPI=1 sh "$MODPATH/import_pif.sh" "$PROP_PATH" || { echo "ERR: Failed to import profile"; exit 1; }
        else
            echo "ERR: import_pif.sh missing"
            exit 1
        fi

        # Purge GMS attestation cache for immediate effect
        if [ -f "$MODPATH/clean_gms.sh" ]; then
            sh "$MODPATH/clean_gms.sh" >/dev/null 2>&1
        elif [ -f "$MODPATH/as_store.sh" ]; then
            ( . "$MODPATH/as_store.sh" 2>/dev/null; command -v as_killpi >/dev/null 2>&1 && as_killpi ) >/dev/null 2>&1
        fi

        echo "OK"
        exit 0
        ;;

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
        echo "Usage: profile_ctl.sh {list|apply <file>|online_list|online_get <code>}"
        exit 1
        ;;
esac
