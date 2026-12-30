#!/system/bin/sh
# Nobi_Integrity_Fix — Fast Live Pipeline Health ("Doctor") JSON Reporter
# Reports local attestation readiness in <150ms for the WebUI Doctor panel.

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
case "$0" in
    */*) MODPATH="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}" ;;
    *)   MODPATH="${MODPATH:-/data/adb/modules/tricky_store}" ;;
esac
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh"
[ -f "$MODPATH/engine.sh" ] && . "$MODPATH/engine.sh" 2>/dev/null
[ -f "$MODPATH/attest.sh" ] && . "$MODPATH/attest.sh" 2>/dev/null

# 1. SELinux
SE=$(getenforce 2>/dev/null)
if [ -z "$SE" ]; then
    case "$(cat /sys/fs/selinux/enforce 2>/dev/null)" in
        1) SE="Enforcing" ;;
        0) SE="Permissive" ;;
        *) SE="Unknown" ;;
    esac
fi

# 2. Boot verified / locked state
BOOT_VERIFIED=$(getprop ro.boot.verifiedbootstate 2>/dev/null)
BOOT_LOCKED=$(getprop ro.boot.vbmeta.device_state 2>/dev/null)
DIGEST=$(getprop ro.boot.vbmeta.digest 2>/dev/null | tr 'A-F' 'a-f' | tr -cd '0-9a-f')
DIGEST_OK=false
case "$DIGEST" in
    ''|*[!0-9a-f]*) DIGEST_OK=false ;;
    *)
        if [ "${#DIGEST}" -eq 64 ]; then
            case "$DIGEST" in *[!0]*) DIGEST_OK=true ;; esac
        fi ;;
esac

# 3. keystore2 (Android 12+) / keystore (Android 10-11) & TEE injection
KS_PROC="keystore2"
KP=$(pidof keystore2 2>/dev/null | awk '{print $1}')
if [ -z "$KP" ]; then
    KP=$(pidof keystore 2>/dev/null | awk '{print $1}')
    [ -n "$KP" ] && KS_PROC="keystore"
fi
KS_INJECTED=false
if [ -n "$KP" ] && [ -r "/proc/$KP/maps" ]; then
    grep -qE '(TEESimulator|TrickyStoreOSS|teesim|tricky_store|inject)' "/proc/$KP/maps" 2>/dev/null && KS_INJECTED=true
fi

TEE_ALIVE=false
if command -v attest_alive >/dev/null 2>&1; then
    attest_alive 2>/dev/null && TEE_ALIVE=true
elif pidof TEESimulator >/dev/null 2>&1; then
    TEE_ALIVE=true
fi

ASW_ALIVE=false
_asw_pid=$(cat "${AS_TMP:-$CONFIG_DIR/nobi/tmp}/aswatcher.pid" 2>/dev/null | tr -cd '0-9')
if [ -n "$_asw_pid" ] && [ -d "/proc/$_asw_pid" ] && tr '\0' ' ' < "/proc/$_asw_pid/cmdline" 2>/dev/null | grep -q 'aswatcher\.sh'; then
    ASW_ALIVE=true
elif pidof aswatcher >/dev/null 2>&1; then
    ASW_ALIVE=true
fi

PTRACE=$(cat /proc/sys/kernel/yama/ptrace_scope 2>/dev/null || echo "n/a")

# 4. PIF config path & patch lock-step
PIF_PATCHED=true
if [ "${ENGINE:-none}" != "none" ]; then
    PIF_PATCHED=false
    for so in "$MODPATH"/zygisk/*.so; do
        [ -f "$so" ] || continue
        grep -aqF '/data/adb/modules/tricky_store' "$so" 2>/dev/null && { PIF_PATCHED=true; break; }
    done
fi

SP_TXT=$(sed -n 's/^system=//p' "$CONFIG_DIR/security_patch.txt" 2>/dev/null | head -1 | tr -d '\r ')
SP_PIF=""
for pf in "$MODPATH/custom.pif.prop" "$MODPATH/pif.prop" "$CONFIG_DIR/custom.pif.prop" "$CONFIG_DIR/pif.prop"; do
    [ -s "$pf" ] || continue
    SP_PIF=$(grep -m1 '^SECURITY_PATCH=' "$pf" 2>/dev/null | cut -d= -f2- | tr -d ' "\r')
    [ -n "$SP_PIF" ] && break
done
_norm_patch() {
    printf '%s' "$1" | sed -E 's/^([0-9]{4})([0-9]{2})([0-9]{2})$/\1-\2-\3/'
}
SP_TXT_N=$(_norm_patch "$SP_TXT")
SP_PIF_N=$(_norm_patch "$SP_PIF")
PATCH_SYNC=false
[ -n "$SP_TXT_N" ] && [ "$SP_TXT_N" = "$SP_PIF_N" ] && PATCH_SYNC=true

# 5. Keybox validity, expiry & CRL status
KB_FILE="$CONFIG_DIR/keybox.xml"
KB_VALID=false
if [ -s "$KB_FILE" ] \
   && head -c 4096 "$KB_FILE" | grep -qiE '<[Kk]eybox|<AndroidAttestation' \
   && grep -q '<PrivateKey' "$KB_FILE" 2>/dev/null \
   && grep -q '<Certificate' "$KB_FILE" 2>/dev/null \
   && grep -q 'BEGIN CERTIFICATE' "$KB_FILE" 2>/dev/null \
   && grep -qiE '</[Kk]eybox>|</AndroidAttestation>' "$KB_FILE" 2>/dev/null; then
    KB_VALID=true
fi

KB_REVOKED=false
KB_REV_REASON=""
KB_EXPIRED=false
KB_CRL_CHECKED=false
if command -v st_get >/dev/null 2>&1; then
    [ "$(st_get keybox_revoked 2>/dev/null)" = "1" ] && KB_REVOKED=true
    KB_REV_REASON=$(st_get keybox_revoked_reason 2>/dev/null)
    _dl=$(st_get keybox_days_left 2>/dev/null)
    case "$_dl" in -[0-9]*) KB_EXPIRED=true ;; esac
    _chk=$(st_get keybox_crl_checked 2>/dev/null)
    case "$_chk" in ''|0|*[!0-9]*) ;; *) KB_CRL_CHECKED=true ;; esac
fi
HAS_BACKUP=false
[ -s "${AS_DIR:-$CONFIG_DIR/nobi}/keybox_backup.xml" ] && HAS_BACKUP=true

# 6. Active conflicting modules & Bootloop Guard state
CONFLICTS=0
for c in tricky_store_v2 TrickyStore tee_simulator TEESimulator TEESimulator-RS teesim \
         safetynet-fix Universal_SafetyNet_Fix MagiskHidePropsConf TA_utl tricky_addon \
         TA_enhanced tsupport-advance Yurikey specter playintegrityfix playintegrityfork \
         play_integrity_fix playcurl playcurlNEXT pif_strong pif_force; do
    [ "$c" = "tricky_store" ] && continue
    [ -d "/data/adb/modules/$c" ] && [ ! -f "/data/adb/modules/$c/disable" ] && CONFLICTS=$((CONFLICTS + 1))
done

_bg_dir="${AS_DIR:-$CONFIG_DIR/nobi}"
GUARD_STREAK=0
AUTO_DISABLED=false
LAST_CRASH_STAGE=""
LAST_CRASH_CAUSE=""
CRASH_COUNT=0
if [ -f "$_bg_dir/boot_guard" ]; then
    _gs=$(sed -n 's/^streak=//p' "$_bg_dir/boot_guard" 2>/dev/null | head -1 | tr -cd '0-9')
    [ -n "$_gs" ] && GUARD_STREAK="$_gs"
    [ "$(sed -n 's/^auto_disabled=//p' "$_bg_dir/boot_guard" 2>/dev/null | head -1)" = "1" ] && AUTO_DISABLED=true
fi
if command -v st_get >/dev/null 2>&1; then
    LAST_CRASH_STAGE=$(st_get last_crash_stage 2>/dev/null)
    LAST_CRASH_CAUSE=$(st_get last_crash_cause 2>/dev/null)
fi
if [ -d "$_bg_dir/crash_reports" ]; then
    CRASH_COUNT=$(ls -1 "$_bg_dir/crash_reports"/crash_*.log 2>/dev/null | wc -l | tr -d ' ')
    case "$CRASH_COUNT" in ''|*[!0-9]*) CRASH_COUNT=0 ;; esac
fi

_esc() {
    printf '%s' "$1" | awk '
        BEGIN { ORS="" }
        {
            if (NR > 1) printf "\\n"
            for (i = 1; i <= length($0); i++) {
                c = substr($0, i, 1)
                if (c == "\\") printf "\\\\"
                else if (c == "\"") printf "\\\""
                else if (c == "\t") printf "\\t"
                else if (c == "\r") printf "\\r"
                else if (c ~ /[[:cntrl:]]/) printf " "
                else printf "%s", c
            }
        }
    '
}

printf '{"selinux":"%s","boot_verified":"%s","boot_locked":"%s","vbmeta_digest_ok":%s,"keystore_proc":"%s","keystore2_pid":"%s","keystore2_injected":%s,"tee_alive":%s,"aswatcher_alive":%s,"ptrace_scope":"%s","pif_patched":%s,"patch_sync":%s,"patch_txt":"%s","patch_pif":"%s","keybox_valid":%s,"keybox_revoked":%s,"keybox_revoked_reason":"%s","keybox_expired":%s,"keybox_crl_checked":%s,"has_backup_keybox":%s,"conflicts":%d,"guard_streak":%d,"auto_disabled":%s,"last_crash_stage":"%s","last_crash_cause":"%s","crash_count":%d}\n' \
    "$(_esc "$SE")" "$(_esc "$BOOT_VERIFIED")" "$(_esc "$BOOT_LOCKED")" "$DIGEST_OK" \
    "$(_esc "$KS_PROC")" "$(_esc "$KP")" "$KS_INJECTED" "$TEE_ALIVE" "$ASW_ALIVE" \
    "$(_esc "$PTRACE")" "$PIF_PATCHED" "$PATCH_SYNC" \
    "$(_esc "$SP_TXT")" "$(_esc "$SP_PIF")" \
    "$KB_VALID" "$KB_REVOKED" "$(_esc "$KB_REV_REASON")" "$KB_EXPIRED" "$KB_CRL_CHECKED" "$HAS_BACKUP" "$CONFLICTS" \
    "$GUARD_STREAK" "$AUTO_DISABLED" "$(_esc "$LAST_CRASH_STAGE")" "$(_esc "$LAST_CRASH_CAUSE")" "$CRASH_COUNT"
