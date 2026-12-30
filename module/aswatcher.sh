#!/system/bin/sh
# Nobi_Integrity_Fix — Shell Target & Conflict Watcher (replaces native bin/*/aswatcher)
#
# Modes:
#   daemon (default) : monitors /data/system/packages.list & /data/adb/modules
#   rescan           : rebuilds target.txt once via build_target_txt.sh
#   conflict         : scans active conflicting modules once via conflict_scan.sh

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
case "$0" in
    */*) MODPATH="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}" ;;
    *)   MODPATH="${MODPATH:-/data/adb/modules/tricky_store}" ;;
esac
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh" && as_init

PIDFILE="${AS_TMP:-$CONFIG_DIR/nobi/tmp}/aswatcher.pid"
mkdir -p "${AS_TMP:-$CONFIG_DIR/nobi/tmp}" 2>/dev/null

run_rescan() {
    [ -f "$MODPATH/build_target_txt.sh" ] || return 0
    pm list packages >/dev/null 2>&1 || return 1
    AS_CFG_ROOT="$CONFIG_DIR" sh "$MODPATH/build_target_txt.sh" "$CONFIG_DIR/target.txt" >/dev/null 2>&1
}

run_conflict() {
    [ -f "$MODPATH/conflict_scan.sh" ] || return 0
    MODPATH="$MODPATH" sh "$MODPATH/conflict_scan.sh" >/dev/null 2>&1
    return 0
}

_pkg_sig() {
    _pl="/data/system/packages.list"
    [ -r "$_pl" ] || { echo ""; return 0; }
    if command -v cksum >/dev/null 2>&1; then
        cut -d' ' -f1 "$_pl" 2>/dev/null | cksum 2>/dev/null | awk '{print $1 ":" $2}'
    else
        wc -l < "$_pl" 2>/dev/null | tr -d ' '
    fi
}

_mod_sig() {
    _md="/data/adb/modules"
    [ -d "$_md" ] || { echo ""; return 0; }
    if command -v cksum >/dev/null 2>&1; then
        ls -1 "$_md" 2>/dev/null | cksum 2>/dev/null | awk '{print $1 ":" $2}'
    else
        ls -1 "$_md" 2>/dev/null | wc -l | tr -d ' '
    fi
}

run_daemon() {
    # Read /proc/self/stat directly (NOT inside $(...)) so we record this daemon's own PID.
    read MY_PID _ < /proc/self/stat 2>/dev/null || MY_PID=$$
    # Replace any stale/previous aswatcher.sh process recorded in PIDFILE.
    if [ -s "$PIDFILE" ]; then
        _old=$(cat "$PIDFILE" 2>/dev/null | tr -cd '0-9')
        if [ -n "$_old" ] && [ "$_old" != "$MY_PID" ] && [ -d "/proc/$_old" ] \
           && tr '\0' ' ' < "/proc/$_old/cmdline" 2>/dev/null | grep -q 'aswatcher\.sh'; then
            kill "$_old" 2>/dev/null || kill -9 "$_old" 2>/dev/null
        fi
    fi

    printf '%s\n' "$MY_PID" > "$PIDFILE"
    _SLEEP_PID=""
    _STOP=0
    trap '_STOP=1; [ -n "$_SLEEP_PID" ] && kill "$_SLEEP_PID" 2>/dev/null; _cur=$(cat "$PIDFILE" 2>/dev/null); [ "$_cur" = "'"$MY_PID"'" ] && rm -f "$PIDFILE"; exit 0' EXIT INT TERM

    # Wait up to 60s for PackageManager if launched during early boot.
    _i=0
    while [ "$_i" -lt 30 ] && [ "$_STOP" = "0" ]; do
        pm list packages >/dev/null 2>&1 && break
        _i=$((_i + 1))
        sleep 2 &
        _SLEEP_PID=$!
        wait "$_SLEEP_PID" 2>/dev/null
        _SLEEP_PID=""
    done

    run_rescan
    run_conflict

    _last_pstat=""
    _last_psig=$(_pkg_sig)
    _last_msig=$(_mod_sig)

    while [ "$_STOP" = "0" ]; do
        sleep 30 &
        _SLEEP_PID=$!
        wait "$_SLEEP_PID" 2>/dev/null
        _SLEEP_PID=""
        [ "$_STOP" = "1" ] && break

        # Keep PIDFILE alive if AS_TMP was pruned.
        [ -f "$PIDFILE" ] || printf '%s\n' "$MY_PID" > "$PIDFILE" 2>/dev/null

        _pstat=$(stat -c '%Y:%s' /data/system/packages.list 2>/dev/null || echo "")
        if [ -n "$_pstat" ] && [ "$_pstat" != "$_last_pstat" ]; then
            _last_pstat="$_pstat"
            _psig=$(_pkg_sig)
            if [ -n "$_psig" ] && [ "$_psig" != "$_last_psig" ]; then
                _last_psig="$_psig"
                run_rescan
            fi
        fi

        _msig=$(_mod_sig)
        if [ -n "$_msig" ] && [ "$_msig" != "$_last_msig" ]; then
            _last_msig="$_msig"
            run_conflict
        fi
    done
}

case "${1:-daemon}" in
    daemon)   run_daemon ;;
    rescan)   run_rescan ;;
    conflict) run_conflict ;;
    *)
        echo "Usage: aswatcher.sh {daemon|rescan|conflict}"
        exit 1
        ;;
esac
