#!/system/bin/sh
# Nobi_Integrity_Fix — Inline Auto-Fix Dispatcher for Pipeline Doctor
#
# Usage:
#   sh doctor_fix.sh {patch|tee|aswatcher|boot|vbmeta|keybox|conflicts}

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
case "$0" in
    */*) MODPATH="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}" ;;
    *)   MODPATH="${MODPATH:-/data/adb/modules/tricky_store}" ;;
esac
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh" && as_init
[ -f "$MODPATH/attest.sh" ] && . "$MODPATH/attest.sh" 2>/dev/null

_aswatcher_pid() {
    _pf="${AS_TMP:-$CONFIG_DIR/nobi/tmp}/aswatcher.pid"
    [ -s "$_pf" ] || return 1
    _p=$(cat "$_pf" 2>/dev/null | tr -cd '0-9')
    [ -n "$_p" ] && [ -d "/proc/$_p" ] && tr '\0' ' ' < "/proc/$_p/cmdline" 2>/dev/null | grep -q 'aswatcher\.sh' || return 1
    echo "$_p"
}

_kill_mod_proc() {
    _name="$1"
    for _pid in $(pidof "$_name" 2>/dev/null); do
        if [ -r "/proc/$_pid/cmdline" ]; then
            _cmd=$(tr '\0' ' ' < "/proc/$_pid/cmdline" 2>/dev/null)
            case "$_name" in
                TEESimulator|TrickyStoreOSS)
                    kill -9 "$_pid" 2>/dev/null || : ;;
                *)
                    case "$_cmd" in
                        *"$MODPATH"*|*/tricky_store/*|*TEESimulator*|*TrickyStoreOSS*)
                            kill -9 "$_pid" 2>/dev/null || : ;;
                    esac ;;
            esac
        fi
    done
}

fix_patch() {
    [ -f "$MODPATH/sync_patch.sh" ] || { echo "ERR: sync_patch.sh missing"; return 1; }
    MODPATH="$MODPATH" sh "$MODPATH/sync_patch.sh" boot >/dev/null 2>&1 || {
        echo "ERR: security patch sync failed"
        return 1
    }
    echo "OK: security patch synced across security_patch.txt and props"
    return 0
}

fix_aswatcher() {
    _scr="$MODPATH/aswatcher.sh"
    [ -f "$_scr" ] || { echo "ERR: aswatcher.sh missing"; return 1; }
    _old=$(_aswatcher_pid 2>/dev/null)
    [ -n "$_old" ] && { kill "$_old" 2>/dev/null || kill -9 "$_old" 2>/dev/null; }
    for _pid in $(pidof aswatcher 2>/dev/null); do kill -9 "$_pid" 2>/dev/null; done
    MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" sh "$_scr" daemon >/dev/null 2>&1 </dev/null &
    sleep 1
    if _aswatcher_pid >/dev/null 2>&1; then
        echo "OK: aswatcher daemon started"
        return 0
    fi
    echo "ERR: aswatcher failed to stay running"
    return 1
}

fix_tee() {
    [ -w /proc/sys/kernel/yama/ptrace_scope ] && echo 0 > /proc/sys/kernel/yama/ptrace_scope 2>/dev/null
    for _p in supervisor daemon TEESimulator; do
        _kill_mod_proc "$_p"
    done
    if command -v attest_start >/dev/null 2>&1; then
        MODDIR="$MODPATH" attest_start >/dev/null 2>&1 </dev/null
    elif [ -x "$MODPATH/supervisor" ] && [ -e "$MODPATH/daemon" ]; then
        "$MODPATH/supervisor" "$MODPATH/daemon" "$MODPATH" >/dev/null 2>&1 </dev/null &
    else
        echo "ERR: TEE supervisor/daemon missing"
        return 1
    fi
    sleep 2
    if ! _aswatcher_pid >/dev/null 2>&1; then
        fix_aswatcher >/dev/null 2>&1 || :
    fi
    if command -v attest_alive >/dev/null 2>&1 && attest_alive 2>/dev/null; then
        echo "OK: TEE attestation daemon restarted"
        return 0
    fi
    if pidof TEESimulator >/dev/null 2>&1 || pidof daemon >/dev/null 2>&1; then
        echo "OK: TEE attestation daemon restarted"
        return 0
    fi
    echo "ERR: TEE daemon failed to start (check daemon logs)"
    return 1
}

fix_boot() {
    if command -v resetprop >/dev/null 2>&1; then
        [ "$(resetprop ro.boot.verifiedbootstate 2>/dev/null)" != "green" ] && resetprop -n ro.boot.verifiedbootstate green 2>/dev/null
        [ "$(resetprop ro.boot.vbmeta.device_state 2>/dev/null)" != "locked" ] && resetprop -n ro.boot.vbmeta.device_state locked 2>/dev/null
    fi
    [ -f "$MODPATH/vbmeta_digest.sh" ] || { echo "ERR: vbmeta_digest.sh missing"; return 1; }
    _bh=$(sh "$MODPATH/vbmeta_digest.sh" 2>/dev/null | tr 'A-F' 'a-f' | tr -d ' \t\r\n')
    case "$_bh" in
        ''|*[!0-9a-f]*) echo "ERR: invalid vbmeta digest computed"; return 1 ;;
    esac
    [ "${#_bh}" -eq 64 ] || { echo "ERR: vbmeta digest length invalid"; return 1; }
    case "$_bh" in *[!0]*) ;; *) echo "ERR: vbmeta digest is all zeros"; return 1 ;; esac

    command -v st_set >/dev/null 2>&1 && st_set boot_hash "$_bh"
    if command -v resetprop >/dev/null 2>&1; then
        resetprop -n ro.boot.vbmeta.digest "$_bh" 2>/dev/null || { echo "ERR: resetprop failed"; return 1; }
    fi
    echo "OK: AVB0 boot props and vbmeta digest synced"
    return 0
}

fix_keybox() {
    if [ "${1:-}" = "sync_first" ] && command -v as_on >/dev/null 2>&1 && ! as_on custom_keybox && [ -f "$MODPATH/keybox_fetch.sh" ]; then
        sh "$MODPATH/keybox_fetch.sh" --force >/dev/null 2>&1
        _rc=$?
        [ "$_rc" = "0" ] && { echo "OK: synced fresh remote keybox"; return 0; }
    fi
    if [ -s "${AS_DIR:-$CONFIG_DIR/nobi}/keybox_backup.xml" ] && [ -f "$MODPATH/keybox_crl.sh" ]; then
        if sh "$MODPATH/keybox_crl.sh" rotate >/dev/null 2>&1; then
            echo "OK: rotated to clean backup keybox"
            return 0
        fi
    fi
    if [ "${1:-}" != "sync_first" ] && command -v as_on >/dev/null 2>&1 && ! as_on custom_keybox && [ -f "$MODPATH/keybox_fetch.sh" ]; then
        sh "$MODPATH/keybox_fetch.sh" --force >/dev/null 2>&1
        _rc=$?
        [ "$_rc" = "0" ] && { echo "OK: synced fresh remote keybox"; return 0; }
        [ "$_rc" = "2" ] && { echo "OK: keybox already up to date"; return 0; }
    elif command -v as_on >/dev/null 2>&1 && as_on custom_keybox; then
        echo "ERR: custom_keybox is ON — import keybox.xml or turn off Custom Local Keybox Mode"
        return 1
    fi
    echo "ERR: unable to fetch remote keybox — check network and Sync Remote"
    return 1
}

fix_conflicts() {
    [ -f "$MODPATH/conflict_scan.sh" ] || { echo "ERR: conflict_scan.sh missing"; return 1; }
    MODPATH="$MODPATH" sh "$MODPATH/conflict_scan.sh" >/dev/null 2>&1
    _cnt=$?
    if [ "$_cnt" -gt 0 ]; then
        echo "OK: disabled $_cnt conflicting module(s) — reboot to apply"
        return 0
    fi
    echo "OK: no active conflicting modules found"
    return 0
}

fix_crl() {
    [ -f "$MODPATH/keybox_crl.sh" ] || { echo "ERR: keybox_crl.sh missing"; return 1; }
    _out=$(sh "$MODPATH/keybox_crl.sh" check --fresh 2>&1)
    _rc=$?
    [ "$_rc" = "0" ] && { echo "OK: keybox serials verified clean in Google CRL"; return 0; }
    [ "$_rc" = "10" ] && { echo "ERR: keybox is REVOKED in Google CRL — Sync Remote or Rotate Backup"; return 1; }
    echo "ERR: Google CRL check failed — verify internet connection"
    return 1
}

fix_clear_guard() {
    [ -f "$MODPATH/boot_guard.sh" ] || { echo "ERR: boot_guard.sh missing"; return 1; }
    MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" sh "$MODPATH/boot_guard.sh" clear >/dev/null 2>&1 || {
        echo "ERR: failed to clear boot guard"
        return 1
    }
    echo "OK: cleared boot crash notice"
    return 0
}

case "${1:-}" in
    patch)       fix_patch ;;
    tee)         fix_tee ;;
    aswatcher)   fix_aswatcher ;;
    boot|vbmeta) fix_boot ;;
    keybox)      fix_keybox ;;
    keybox_sync) fix_keybox sync_first ;;
    crl)         fix_crl ;;
    conflicts)   fix_conflicts ;;
    clear_guard) fix_clear_guard ;;
    *)
        echo "Usage: doctor_fix.sh {patch|tee|aswatcher|boot|vbmeta|keybox|crl|conflicts|clear_guard}"
        exit 1
        ;;
esac
