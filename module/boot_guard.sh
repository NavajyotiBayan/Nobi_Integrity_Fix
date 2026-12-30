#!/system/bin/sh
# Nobi_Integrity_Fix — Bootloop Guard, Stage Tracer & Early Crash Forensics
#
# Tracks boot progress across reboots without external binaries:
#   - Marks pending=1 in nobi/boot_guard at post-fs-data entry
#   - Logs stage breadcrumbs in nobi/logs/boot_trace.log (rotated to .prev.log)
#   - Captures pstore/ramoops, bootreason, avc denials, tombstones, and
#     tee_daemon stderr when a prior boot never settled or daemon crash-loops
#   - Auto-disables module ($MODPATH/disable) after >= 2 consecutive failed boots
#   - Clears pending=0 & streak=0 once Android settles post boot_completed

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
if [ -z "${MODPATH:-}" ]; then
    case "$0" in
        *boot_guard.sh)
            case "$0" in */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;; *) MODPATH="$PWD" ;; esac ;;
    esac
fi
: "${MODPATH:=/data/adb/modules/tricky_store}"

[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh"
: "${AS_DIR:=$CONFIG_DIR/nobi}"
: "${AS_LOGS:=$AS_DIR/logs}"
BG_FILE="$AS_DIR/boot_guard"
BG_TRACE="$AS_LOGS/boot_trace.log"
BG_TRACE_PREV="$AS_LOGS/boot_trace.prev.log"
BG_TEE_LOG="$AS_LOGS/tee_daemon.log"
BG_TEE_PREV="$AS_LOGS/tee_daemon.prev.log"
BG_CRASH_DIR="$AS_DIR/crash_reports"
BG_THRESH="${BG_THRESH:-2}"

_bg_init_dirs() {
    mkdir -p "$AS_DIR" "$AS_LOGS" "$BG_CRASH_DIR" 2>/dev/null || :
    chmod 700 "$AS_DIR" "$AS_LOGS" "$BG_CRASH_DIR" 2>/dev/null || :
}

_bg_boot_id() {
    cat /proc/sys/kernel/random/boot_id 2>/dev/null | tr -d ' \t\r\n'
}

_bg_ts() {
    date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || date +%s 2>/dev/null || echo "0"
}

_bg_stamp() {
    date '+%Y%m%d-%H%M%S' 2>/dev/null || date +%s 2>/dev/null || echo "$$"
}

_bg_get() {
    [ -f "$BG_FILE" ] || return 0
    sed -n "s/^$1=//p" "$BG_FILE" 2>/dev/null | head -1 | tr -d '\r'
}

_bg_write() {
    # Usage: _bg_write pending streak stage boot_id auto_disabled mirror_pending last_report
    _bg_init_dirs
    {
        printf 'pending=%s\n' "${1:-0}"
        printf 'streak=%s\n' "${2:-0}"
        printf 'stage=%s\n' "${3:-init}"
        printf 'boot_id=%s\n' "${4:-}"
        printf 'auto_disabled=%s\n' "${5:-0}"
        printf 'mirror_pending=%s\n' "${6:-0}"
        printf 'last_report=%s\n' "${7:-}"
        printf 'updated_at=%s\n' "$(_bg_ts)"
    } > "${BG_FILE}.tmp.$$" 2>/dev/null && mv -f "${BG_FILE}.tmp.$$" "$BG_FILE" || rm -f "${BG_FILE}.tmp.$$" 2>/dev/null
    chmod 600 "$BG_FILE" 2>/dev/null || :
}

bg_log() {
    _bg_init_dirs
    printf '[%s] %s\n' "$(_bg_ts)" "$*" >> "$BG_TRACE" 2>/dev/null || :
}

bg_stage() {
    _st="$1"
    _bg_init_dirs
    printf '[%s] STAGE: %s\n' "$(_bg_ts)" "$_st" >> "$BG_TRACE" 2>/dev/null || :
    _p=$(_bg_get pending); [ -n "$_p" ] || _p=1
    _sr=$(_bg_get streak); [ -n "$_sr" ] || _sr=0
    _bid=$(_bg_get boot_id); [ -n "$_bid" ] || _bid=$(_bg_boot_id)
    _ad=$(_bg_get auto_disabled); [ -n "$_ad" ] || _ad=0
    _mp=$(_bg_get mirror_pending); [ -n "$_mp" ] || _mp=0
    _lr=$(_bg_get last_report)
    _bg_write "$_p" "$_sr" "$_st" "$_bid" "$_ad" "$_mp" "$_lr"
}

_bg_diagnose_stage() {
    _ds="$1"
    _cause="Unknown boot failure"
    case "$_ds" in
        *boot_guard*|*as_init*)
            _cause="Failed during early module initialization (storage/config)" ;;
        *common_setup*)
            _cause="Failed during ROM overlay/whiteout staging (common_setup.sh / app_replace_list.txt)" ;;
        *sync_patch*)
            _cause="Failed while synchronizing security patch properties (sync_patch.sh)" ;;
        *boot_props*)
            _cause="Failed during boot property patching (ro.debuggable / vbmeta / tags)" ;;
        *rom_spoof_block*)
            _cause="Failed while suppressing ROM spoofer props (rom_spoof_block.sh)" ;;
        *post_fs_data_done*|*service_start*)
            _cause="Android framework/Zygote crashed after post-fs-data (check Zygisk .so, sepolicy.rule, or overlays)" ;;
        *conflict_scan*)
            _cause="Failed during conflicting module scan" ;;
        *boot_completed_props*)
            _cause="Failed shortly after boot_completed (late resetprop or Settings.Secure hook)" ;;
        *attest_start*|*daemon_watchdog*)
            _cause="TEESimulator-RS daemon / keystore injection crash or SELinux denial" ;;
        *)
            _cause="Boot failed before system settled (last stage: ${_ds:-unknown})" ;;
    esac

    if [ -s "$BG_TEE_PREV" ] && grep -qiE 'denied|panic|fatal|error|segfault|aborted' "$BG_TEE_PREV" 2>/dev/null; then
        _cause="$_cause (errors found in tee_daemon.prev.log)"
    elif [ -s "$BG_TEE_LOG" ] && grep -qiE 'denied|panic|fatal|error|segfault|aborted' "$BG_TEE_LOG" 2>/dev/null; then
        _cause="$_cause (errors found in tee_daemon.log)"
    elif [ -s "$BG_TRACE_PREV" ] && grep -qiE 'ERR|FAIL|denied' "$BG_TRACE_PREV" 2>/dev/null; then
        _cause="$_cause (errors logged in boot_trace.prev.log)"
    elif [ -s "$BG_TRACE" ] && grep -qiE 'ERR|FAIL|denied' "$BG_TRACE" 2>/dev/null; then
        _cause="$_cause (errors logged in boot_trace.log)"
    fi
    printf '%s' "$_cause"
}

_bg_redact_stream() {
    _bg_ak=$(command -v as_get >/dev/null 2>&1 && as_get keybox_api_key 2>/dev/null)
    _bg_tk=$(command -v as_get >/dev/null 2>&1 && as_get github_token 2>/dev/null)
    CL_AK="$_bg_ak" CL_TK="$_bg_tk" awk '
        function redact_all(line, sec, rep,   out, slen, idx) {
            slen = length(sec)
            if (slen < 6) return line
            out = ""
            while ((idx = index(line, sec)) > 0) {
                out = out substr(line, 1, idx - 1) rep
                line = substr(line, idx + slen)
            }
            return out line
        }
        BEGIN {
            ak = ENVIRON["CL_AK"]
            tk = ENVIRON["CL_TK"]
            in_pk = 0
            in_pem = 0
        }
        {
            if (in_pk) {
                if (tolower($0) ~ /<\/privatekey>/) in_pk = 0
                next
            }
            if (tolower($0) ~ /<privatekey[^>]*>/) {
                if (tolower($0) !~ /<\/privatekey>/) in_pk = 1
                print "<PrivateKey>[REDACTED_PRIVATE_KEY]</PrivateKey>"
                next
            }
            if (in_pem) {
                if ($0 ~ /-----END [A-Z0-9 ]*PRIVATE KEY-----/) in_pem = 0
                next
            }
            if ($0 ~ /-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----/) {
                if ($0 !~ /-----END [A-Z0-9 ]*PRIVATE KEY-----/) in_pem = 1
                print "[REDACTED_PRIVATE_KEY]"
                next
            }
            $0 = redact_all($0, ak, "[REDACTED_API_KEY]")
            $0 = redact_all($0, tk, "[REDACTED_TOKEN]")
            print
        }
    ' | sed -E \
        -e 's/([?&]([Ss][Ee][Cc][Rr][Ee][Tt]|[Aa][Pp][Ii]_?[Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss]_?[Tt][Oo][Kk][Ee][Nn]|[Aa][Uu][Tt][Hh]_?[Tt][Oo][Kk][Ee][Nn]|[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Ss][Ii][Gg])=)[^&[:space:]'\''"]+/\1[REDACTED]/g' \
        -e 's#(https?://)[^/@[:space:]'\''"]+:[^/@[:space:]'\''"]+@#\1[REDACTED]@#g' \
        -e 's/(([Pp][Rr][Oo][Xx][Yy]-)?[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]|[Xx]-[Aa][Pp][Ii]-[Kk][Ee][Yy]|[Xx]-[Aa][Uu][Tt][Hh]-[Tt][Oo][Kk][Ee][Nn]|([Ss][Ee][Tt]-)?[Cc][Oo][Oo][Kk][Ii][Ee]):[[:space:]]*[^"'\''}]+/\1: [REDACTED]/g' \
        -e 's/(^|[^A-Za-z0-9_])(["'\'']?([Aa][Cc][Cc][Ee][Ss][Ss]_?[Tt][Oo][Kk][Ee][Nn]|[Aa][Uu][Tt][Hh]_?[Tt][Oo][Kk][Ee][Nn]|[Aa][Pp][Ii]_?[Kk][Ee][Yy]|[Cc][Ll][Ii][Ee][Nn][Tt]_?[Ss][Ee][Cc][Rr][Ee][Tt]|[Gg][Ii][Tt][Hh][Uu][Bb]_?[Tt][Oo][Kk][Ee][Nn]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Ss][Ii][Gg])["'\'']?[[:space:]]*[:=][[:space:]]*["'\'']?)[^[:space:]&"'\'',;}]+/\1\2[REDACTED]/g' \
        -e 's/ghp_[A-Za-z0-9_]+/ghp_[REDACTED]/g' \
        -e 's/github_pat_[A-Za-z0-9_]+/github_pat_[REDACTED]/g' \
        -e 's/kbh_[A-Za-z0-9_-]+/kbh_[REDACTED]/g'
}

bg_collect_crash() {
    _cstage="${1:-unknown}"
    _cstreak="${2:-1}"
    _bg_init_dirs
    _stamp=$(_bg_stamp)
    _rpt="$BG_CRASH_DIR/crash_${_stamp}_s${_cstreak}.log"
    _idx=1
    while [ -e "$_rpt" ]; do
        _idx=$((_idx + 1))
        _rpt="$BG_CRASH_DIR/crash_${_stamp}_s${_cstreak}_${_idx}.log"
    done
    _diag=$(_bg_diagnose_stage "$_cstage")

    {
        echo "=================================================="
        echo "Nobi_Integrity_Fix — Boot / Crash Forensic Report"
        echo "=================================================="
        echo "Generated    : $(_bg_ts)"
        echo "Version      : $(grep -m1 '^version=' "$MODPATH/module.prop" 2>/dev/null | cut -d= -f2-)"
        echo "Fail Streak  : $_cstreak"
        echo "Last Stage   : ${_cstage:-unknown}"
        echo "Probable Cause: $_diag"
        echo "Device       : $(getprop ro.product.manufacturer 2>/dev/null) $(getprop ro.product.model 2>/dev/null) (API $(getprop ro.build.version.sdk 2>/dev/null), $(uname -m 2>/dev/null))"
        echo "Boot Reason  : $(getprop sys.boot.reason 2>/dev/null) / $(getprop ro.boot.bootreason 2>/dev/null)"
        echo "SELinux      : $(getenforce 2>/dev/null || cat /sys/fs/selinux/enforce 2>/dev/null || echo unknown)"
        echo ""

        echo "=== Previous Boot Stage Trace (boot_trace.prev.log) ==="
        if [ -s "$BG_TRACE_PREV" ]; then
            tail -n 100 "$BG_TRACE_PREV" 2>/dev/null
        elif [ -s "$BG_TRACE" ]; then
            tail -n 100 "$BG_TRACE" 2>/dev/null
        else
            echo "(none)"
        fi
        echo ""

        echo "=== Previous TEE Daemon Output (tee_daemon.prev.log / tee_daemon.log) ==="
        if [ -s "$BG_TEE_PREV" ]; then
            tail -n 80 "$BG_TEE_PREV" 2>/dev/null
        elif [ -s "$BG_TEE_LOG" ]; then
            tail -n 80 "$BG_TEE_LOG" 2>/dev/null
        else
            echo "(none)"
        fi
        echo ""

        echo "=== Kernel pstore / ramoops / last_kmsg (tail) ==="
        _ps_found=0
        for _pf in /sys/fs/pstore/console-ramoops* /sys/fs/pstore/dmesg-ramoops* /proc/last_kmsg; do
            [ -r "$_pf" ] || continue
            _ps_found=1
            echo "--- $_pf ---"
            tail -n 120 "$_pf" 2>/dev/null
        done
        [ "$_ps_found" -eq 0 ] && echo "(pstore/last_kmsg unavailable)"
        echo ""

        echo "=== SELinux Denials & Keystore/Zygote dmesg ==="
        if command -v dmesg >/dev/null 2>&1; then
            dmesg 2>/dev/null | grep -iE 'avc: *denied|keystore|zygote|TEESimulator|TrickyStore|tricky_store|libinject|init:.*panic|Fatal' | tail -n 80 || true
        else
            echo "(dmesg unavailable)"
        fi
        echo ""

        echo "=== Recent Native Crash Tombstones (headers) ==="
        _tb_found=0
        for _tb in $(ls -t /data/tombstones/tombstone_* 2>/dev/null | head -n 3); do
            [ -r "$_tb" ] || continue
            _tb_found=1
            echo "--- $_tb ---"
            head -n 45 "$_tb" 2>/dev/null
        done
        [ "$_tb_found" -eq 0 ] && echo "(none readable)"
        echo ""

        echo "=== Recent Crash Logcat ==="
        if command -v logcat >/dev/null 2>&1; then
            logcat -d -b crash -t 80 2>/dev/null || true
        fi
        echo ""

        echo "=== Active Modules & Key Props ==="
        for _m in /data/adb/modules/*/; do
            [ -d "$_m" ] || continue
            _bn=${_m%/}; _bn=${_bn##*/}
            _fl=""
            [ -f "$_m/disable" ] && _fl="$_fl [DISABLED]"
            [ -d "$_m/zygisk" ] && _fl="$_fl [ZYGISK]"
            echo " - $_bn$_fl"
        done
        echo "Submit at: https://github.com/NavajyotiBayan/Nobi_Integrity_Fix/issues/new?template=bug_report.yml"
    } | _bg_redact_stream > "${_rpt}.tmp.$$" 2>/dev/null && mv -f "${_rpt}.tmp.$$" "$_rpt" || rm -f "${_rpt}.tmp.$$" 2>/dev/null
    chmod 600 "$_rpt" 2>/dev/null || :

    # Keep only the 5 newest crash reports
    _old_list=$(ls -t "$BG_CRASH_DIR"/crash_*.log 2>/dev/null | awk 'NR > 5')
    for _old in $_old_list; do rm -f "$_old" 2>/dev/null; done

    if command -v st_set_multi >/dev/null 2>&1; then
        st_set_multi last_crash_report "$_rpt" last_crash_stage "$_cstage" last_crash_cause "$_diag"
    fi
    printf '%s' "$_rpt"
}

_bg_set_guard_desc() {
    _prop="$MODPATH/module.prop"
    [ -f "$_prop" ] || return 0
    _want="description=🛑 [BOOTLOOP GUARD] Disabled after boot fail (${1:-boot}) · See Download/Nobi_Crash_Report_*.txt"
    _tmp="${_prop}.tmp.$$"
    BG_DESC="$_want" awk '!done && /^description=/ { print ENVIRON["BG_DESC"]; done=1; next } { print }' "$_prop" > "$_tmp" 2>/dev/null && mv -f "$_tmp" "$_prop" || rm -f "$_tmp" 2>/dev/null
}

bg_begin() {
    _bg_init_dirs
    # Preserve last boot's trace and daemon output before starting a new boot log
    [ -s "$BG_TRACE" ] && mv -f "$BG_TRACE" "$BG_TRACE_PREV" 2>/dev/null
    [ -s "$BG_TEE_LOG" ] && mv -f "$BG_TEE_LOG" "$BG_TEE_PREV" 2>/dev/null
    : > "$BG_TRACE" 2>/dev/null
    chmod 600 "$BG_TRACE" 2>/dev/null || :

    _cur_bid=$(_bg_boot_id)
    _prev_pend=$(_bg_get pending)
    _prev_str=$(_bg_get streak)
    _prev_stg=$(_bg_get stage)
    _prev_bid=$(_bg_get boot_id)
    _prev_mp=$(_bg_get mirror_pending)
    _prev_lr=$(_bg_get last_report)

    case "$_prev_str" in ''|*[!0-9]*) _prev_str=0 ;; esac
    case "$_prev_mp" in 1) ;; *) _prev_mp=0 ;; esac

    _guard_on=1
    command -v as_on >/dev/null 2>&1 && { as_on bootloop_guard || _guard_on=0; }

    # Detect prior incomplete boot (ignore duplicate run inside the exact same boot_id)
    if [ "$_prev_pend" = "1" ] && { [ -z "$_prev_bid" ] || [ -z "$_cur_bid" ] || [ "$_prev_bid" != "$_cur_bid" ]; }; then
        _new_str=$((_prev_str + 1))
        bg_log "WARN: prior boot did not settle (streak=$_new_str, prev_stage=${_prev_stg:-unknown})"
        _prev_lr=$(bg_collect_crash "${_prev_stg:-unknown}" "$_new_str")
        _prev_mp=1

        if [ "$_guard_on" = "1" ] && [ "$_new_str" -ge "$BG_THRESH" ]; then
            touch "$MODPATH/disable" 2>/dev/null || :
            _bg_write 0 "$_new_str" "${_prev_stg:-tripped}" "$_cur_bid" 1 1 "$_prev_lr"
            _bg_set_guard_desc "$_prev_stg"
            bg_log "CRITICAL: Bootloop Guard tripped at streak=$_new_str — wrote $MODPATH/disable and skipped module hooks"
            return 2
        fi
        _bg_write 1 "$_new_str" "[01] boot_guard_init" "$_cur_bid" 0 "$_prev_mp" "$_prev_lr"
    else
        _bg_write 1 0 "[01] boot_guard_init" "$_cur_bid" 0 "$_prev_mp" "$_prev_lr"
    fi

    bg_log "[01] boot_guard_init (API=$(getprop ro.build.version.sdk 2>/dev/null), ABI=$(uname -m 2>/dev/null), guard=$_guard_on)"
    return 0
}

bg_is_tripped() {
    [ -f "$MODPATH/disable" ] && [ "$(_bg_get auto_disabled)" = "1" ]
}

bg_mirror_sdcard() {
    _mp=$(_bg_get mirror_pending)
    _lr=$(_bg_get last_report)
    case "$_lr" in
        "$BG_CRASH_DIR"/crash_*.log) ;;
        *) return 1 ;;
    esac
    case "$_lr" in *..*|*' '*) return 1 ;; esac
    [ "$_mp" = "1" ] && [ -f "$_lr" ] && [ ! -L "$_lr" ] && [ -s "$_lr" ] || return 0

    _dl="/sdcard/Download"
    _i=0
    while [ "$_i" -lt 20 ]; do
        [ -d /sdcard ] && { [ -d "$_dl" ] || mkdir -p "$_dl" 2>/dev/null; }
        [ -d "$_dl" ] && [ -w "$_dl" ] && break
        _i=$((_i + 1))
        sleep 2
    done
    [ -d "$_dl" ] && [ -w "$_dl" ] || return 1

    _dst="$_dl/Nobi_Crash_Report_${_lr##*/crash_}"
    case "$_dst" in *.txt) ;; *) _dst="${_dst%.log}.txt" ;; esac
    cp -f "$_lr" "$_dst" 2>/dev/null && chmod 644 "$_dst" 2>/dev/null || return 1
    bg_log "mirrored crash report to $_dst"

    _bg_write "$(_bg_get pending)" "$(_bg_get streak)" "$(_bg_get stage)" "$(_bg_get boot_id)" "$(_bg_get auto_disabled)" 0 "$_lr"
    return 0
}

bg_mark_settled() {
    _cur_bid=$(_bg_boot_id)
    _lr=$(_bg_get last_report)
    _bg_write 0 0 "[11] settled_ok" "$_cur_bid" 0 "$(_bg_get mirror_pending)" "$_lr"
    bg_log "[11] settled_ok — boot_guard cleared (streak=0)"
    bg_mirror_sdcard >/dev/null 2>&1 || :
}

bg_clear() {
    rm -f "$MODPATH/disable" 2>/dev/null || :
    _bg_write 0 0 "cleared" "$(_bg_boot_id)" 0 0 ""
    if command -v st_del >/dev/null 2>&1; then
        st_del last_crash_report
        st_del last_crash_stage
        st_del last_crash_cause
    fi
    [ -s "$MODPATH/status_fetch.sh" ] && MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" sh "$MODPATH/status_fetch.sh" auto >/dev/null 2>&1 || :
    echo "OK: boot guard cleared and module re-enabled"
}

case "${1:-}" in
    begin)   bg_begin ;;
    settled) bg_mark_settled ;;
    mirror)  bg_mirror_sdcard ;;
    clear)   bg_clear ;;
    crash)   bg_collect_crash "${2:-manual}" "${3:-1}" ;;
esac
