#!/system/bin/sh
# Nobi_Integrity_Fix — log collector.
#
# Dumps a diagnostic bundle to /sdcard so a user can attach it to a GitHub
# issue. Deliberately does NOT include the keybox contents (it holds private
# keys) — only its name, size, hash and shape. The spoofed Pixel fingerprint IS
# included: it is fake by design and is exactly what a support request needs.
# Nothing here reads the serial, IMEI, Android ID or accounts; private custom
# keybox URLs, GitHub repo names, timezone, and non-core target apps are masked.
#
# Run it three ways:
#   - the "Collect logs" button in the WebUI (KSU / APatch / the standalone app)
#   - sh /data/adb/modules/tricky_store/collect_logs.sh   (root shell)
#   - sh action.sh logs
#
# Every network / IPC step is wall-clock bounded: the WebUI waits ~90 s for the
# output path, so a dead network must not turn the button into a hang.
#
# Prints the output path on the last line so callers can show it.

MODDIR="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}"
# fall back to the script dir or install path if run from a copy elsewhere
[ -f "$MODDIR/as_store.sh" ] || MODDIR=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -f "$MODDIR/as_store.sh" ] || MODDIR=/data/adb/modules/tricky_store
CFG="${CONFIG_DIR:-/data/adb/tricky_store}"
CONFIG_DIR="$CFG"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CFG}"
[ -f "$MODDIR/as_store.sh" ] && MODPATH="$MODDIR" . "$MODDIR/as_store.sh"
_cfg_url=$(command -v as_get >/dev/null 2>&1 && as_get keybox_url 2>/dev/null)
_cfg_repo=$(command -v as_get >/dev/null 2>&1 && as_get github_repo 2>/dev/null)
_cfg_apikey=$(command -v as_get >/dev/null 2>&1 && as_get keybox_api_key 2>/dev/null)
if [ -n "${KEYBOX_BASE_URL:-}" ]; then
    KEY_HOST="$KEYBOX_BASE_URL"
    KURL="$KEY_HOST"
elif [ -n "$_cfg_url" ]; then
    KEY_HOST=$(echo "$_cfg_url" | sed -E 's#^(https?://[^/]+).*#\1#')
    KURL="$_cfg_url"
elif [ -n "$_cfg_repo" ]; then
    KEY_HOST="https://api.github.com"
    KURL="https://api.github.com/zen"
else
    KEY_HOST="https://android.googleapis.com"
    KURL="https://android.googleapis.com/attestation/status"
fi

# Timestamped filename so repeated collections don't overwrite each other. If
# date is somehow unavailable, fall back to a fixed name. /sdcard can be
# unavailable (FBE still locked, work profile, unmounted) — fall back to the
# config dir rather than reporting a path that does not exist.
STAMP=$(date +%Y%m%d-%H%M%S 2>/dev/null)
NAME="Nobi_Integrity_Fix-log${STAMP:+-$STAMP}.txt"
OUT="/sdcard/$NAME"
( : > "$OUT" ) 2>/dev/null || OUT="$CFG/$NAME"

# busybox for the tools toybox may lack (sha256sum on old devices, etc.)
BB=""
for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox; do
    [ -x "$bb" ] && BB="$bb" && break
done
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; elif [ -n "$BB" ]; then "$BB" sha256sum; else echo "n/a"; fi; }

# bounded SECS cmd... — hard wall-clock cap (same helper as keybox_fetch.sh).
# toybox timeout (Android 10+) and busybox timeout both take -k; -k SIGKILLs a
# command that ignores the SIGTERM, which a `sh` waiting on a child would defer.
TO=""
if timeout -k 1 5 true >/dev/null 2>&1; then TO="timeout -k 2"
elif timeout 5 true >/dev/null 2>&1; then TO="timeout"
elif [ -n "$BB" ] && "$BB" timeout -k 1 5 true >/dev/null 2>&1; then TO="$BB timeout -k 2"
elif [ -n "$BB" ] && "$BB" timeout 5 true >/dev/null 2>&1; then TO="$BB timeout"
fi
bounded() { _bs="$1"; shift; if [ -n "$TO" ]; then $TO "$_bs" "$@"; else "$@"; fi; }

# ABI detection for network diagnostics.
case "$(uname -m)" in
    aarch64) ABI=arm64-v8a ;; armv7*|armv8l) ABI=armeabi-v7a ;;
    x86_64) ABI=x86_64 ;; i?86) ABI=x86 ;; *) ABI="" ;;
esac

sec() { echo ""; echo "===== $* ====="; }
props() { for p in "$@"; do echo "$p=$(getprop "$p" 2>/dev/null)"; done; }
# tail_or NAME FILE N — tail a file, or say it is missing/empty (a bare
# `cmd | tail || echo none` never fires: tail exits 0 on empty input).
tail_or() { if [ -s "$2" ]; then tail -n "$3" "$2" | sed -E 's/([?&]secret=)[^&[:space:]]+/\1[REDACTED]/g'; else echo "$1: none"; fi; }

# Engine adapters. engine.sh (PIF side) and attest.sh (keystore side) define
# functions + a few variables and have no side effects when sourced; they tell
# us which prop file the zygisk really reads and which process is the engine.
MODPATH="$MODDIR"; CONFIG_DIR="$CFG"
ENGINE=""; ATTEST=""; ATTEST_NAME=""
[ -f "$MODDIR/engine.sh" ] && . "$MODDIR/engine.sh" 2>/dev/null
[ -f "$MODDIR/attest.sh" ] && . "$MODDIR/attest.sh" 2>/dev/null
ENGINE_PROC=TEESimulator

{
echo "Nobi_Integrity_Fix diagnostic log"
echo "generated: $(date -u 2>/dev/null)"

sec "Module"
grep -E '^(name|version|versionCode|description)=' "$MODDIR/module.prop" 2>/dev/null
echo "engine (PIF): ${ENGINE:-none}${ENGINE_NAME:+ ($ENGINE_NAME)}"
echo "engine (attestation): ${ATTEST:-?}${ATTEST_NAME:+ ($ATTEST_NAME)}"
for f in disable remove update skip_mount .bootstrapped skipdelprop skippersistprop; do
    [ -e "$MODDIR/$f" ] && echo "module flag: $f"
done
[ -d /data/adb/modules_update/tricky_store ] && echo "UPDATE PENDING in modules_update — reboot required"
echo "--- module dir (names only)"
ls -A "$MODDIR" 2>/dev/null | tr '\n' ' '; echo
for d in zygisk lib; do
    [ -d "$MODDIR/$d" ] && echo "$d/: $(cd "$MODDIR/$d" 2>/dev/null && find . -type f 2>/dev/null | sed 's|^\./||' | tr '\n' ' ')"
done
# build.sh binary-patches PIF's zygisk lib to read its config from OUR module
# dir; an unpatched lib reads /data/adb/modules/playintegrityfix and spoofs nothing.
for so in "$MODDIR"/zygisk/*.so; do
    [ -f "$so" ] || continue
    if grep -aqF '/data/adb/modules/tricky_store' "$so"; then echo "${so##*/}: config path patched ok"
    else echo "${so##*/}: config path NOT patched (bad build)"; fi
done

sec "Device / ROM"
props ro.product.brand ro.product.model ro.product.device ro.product.vendor.name \
      ro.build.version.release ro.build.version.sdk ro.product.first_api_level \
      ro.build.fingerprint ro.build.id ro.build.display.id ro.build.version.incremental \
      ro.build.type ro.build.tags ro.build.date.utc \
      ro.build.version.security_patch ro.vendor.build.security_patch \
      ro.product.cpu.abi ro.product.cpu.abilist ro.boot.hardware ro.kernel.qemu \
      ro.lineage.version ro.modversion
echo "kernel: $(uname -r -m 2>/dev/null)"

# The BASIC verdict is DroidGuard's environment check, not attestation. These
# are the props it (and every root detector) looks at first; a permissive
# SELinux, a debuggable build or an orange boot state fails BASIC no matter how
# good the keybox is.
#
# NOTE: service.sh / post-fs-data.sh resetprop the ro.boot.* lock-state props to
# green/locked device-wide, so getprop shows the SPOOFED value. The kernel
# command line (androidboot.*) is the unspoofed truth — read both.
sec "Integrity blockers (BASIC fails on any of these)"
SE=$(getenforce 2>/dev/null)
[ -z "$SE" ] && { case "$(cat /sys/fs/selinux/enforce 2>/dev/null)" in 1) SE=Enforcing ;; 0) SE=Permissive ;; *) SE=unknown ;; esac; }
case "$SE" in
    Enforcing) echo "selinux: Enforcing" ;;
    Permissive) echo "selinux: PERMISSIVE  <-- Play Integrity can NOT pass while SELinux is permissive; fix the ROM/kernel first" ;;
    *) echo "selinux: $SE (could not read)" ;;
esac
echo "--- kernel cmdline (real boot state, not spoofable by resetprop)"
tr ' ' '\n' < /proc/cmdline 2>/dev/null | grep -E '^androidboot\.(verifiedbootstate|vbmeta\.device_state|flash\.locked|veritymode|secureboot|selinux|warranty_bit|mode|bootmode)=' || echo "(no androidboot.* in cmdline)"
grep -E '^androidboot\.(verifiedbootstate|vbmeta\.device_state|flash\.locked|veritymode|selinux)' /proc/bootconfig 2>/dev/null
echo "--- props (as processes see them; ro.boot.* lock props are pinned by the module)"
props ro.boot.verifiedbootstate ro.boot.flash.locked ro.boot.vbmeta.device_state \
      ro.boot.veritymode ro.boot.vbmeta.digest ro.boot.verifiedbooterror \
      ro.boot.warranty_bit ro.is_ever_orange ro.debuggable ro.secure ro.adb.secure \
      ro.crypto.state ro.boot.mode ro.bootmode
echo "--- clock (a wrong clock breaks TLS to the mirror and attestation validity)"
echo "utc: $(date -u 2>/dev/null)  epoch: $(date +%s 2>/dev/null)  build.date.utc: $(getprop ro.build.date.utc)"
[ "$(date +%s 2>/dev/null || echo 0)" -lt "$(getprop ro.build.date.utc 2>/dev/null || echo 0)" ] 2>/dev/null && echo "CLOCK IS BEHIND THE ROM BUILD DATE"
echo "uptime: $(cut -d' ' -f1 /proc/uptime 2>/dev/null)s  boot_completed: $(getprop sys.boot_completed)"

sec "Root manager / Zygisk"
echo "KSU: $([ -d /data/adb/ksu ] && echo yes || echo no)$([ -x /data/adb/ksud ] && echo " ($(bounded 3 /data/adb/ksud -V 2>/dev/null | head -1))")"
echo "APatch: $([ -d /data/adb/ap ] && echo yes || echo no)$([ -x /data/adb/apd ] && echo " ($(bounded 3 /data/adb/apd -V 2>/dev/null | head -1))")"
if [ -d /data/adb/magisk ]; then
    echo "Magisk: yes ($(bounded 3 magisk -v 2>/dev/null || echo 'version n/a'), code $(bounded 3 magisk -V 2>/dev/null || echo n/a))"
    # Built-in Zygisk must be OFF when Zygisk Next / ReZygisk provides it.
    echo "magisk builtin zygisk: $(bounded 3 magisk --sqlite "select value from settings where key='zygisk'" 2>/dev/null | sed 's/.*value=//' | grep . || echo unknown)"
    # PlayIntegrityFork wants GMS *out* of the denylist (it handles the unstable
    # process itself); the enforce toggle and the two Google entries are what
    # matter, so list only those.
    if bounded 3 magisk --denylist status >/dev/null 2>&1; then echo "denylist enforced: yes"; else echo "denylist enforced: no"; fi
    echo "denylist google entries: $(bounded 3 magisk --denylist ls 2>/dev/null | grep -E 'com.google.android.gms|com.android.vending' | tr '\n' ' ' | grep . || echo none)"
else
    echo "Magisk: no"
fi
# Zygisk providers publish their live injection state in their own description.
for z in zygisksu rezygisk neozygisk zygisk_neo; do
    [ -f "/data/adb/modules/$z/module.prop" ] && echo "$z: $(grep -m1 '^description=' "/data/adb/modules/$z/module.prop" | cut -d= -f2-)$([ -f "/data/adb/modules/$z/disable" ] && echo ' [DISABLED]')"
done
[ -d /data/adb/modules/zygisk_shamiko ] && echo "shamiko: present$([ -f /data/adb/shamiko/whitelist ] && echo ' (whitelist mode)')"
ls -d /data/adb/modules/*lsposed* /data/adb/lspd 2>/dev/null | sed 's/^/xposed: /'
echo "ptrace_scope: $(cat /proc/sys/kernel/yama/ptrace_scope 2>/dev/null || echo n/a)  (2/3 = injecting into keystore2 cannot work)"
echo "--- installed modules (state)"
for m in /data/adb/modules/*/; do
    n=${m%/}; n=${n##*/}; s=""
    [ -f "$m/disable" ] && s="$s DISABLED"; [ -f "$m/remove" ] && s="$s REMOVE"
    [ -f "$m/update" ] && s="$s update"; [ -d "$m/zygisk" ] && s="$s zygisk"
    echo "$n$s"
done

sec "Google apps"
for pkg in com.google.android.gms com.android.vending; do
    v=$(bounded 10 dumpsys package "$pkg" 2>/dev/null | grep -m1 versionName | sed 's/^[[:space:]]*versionName=//')
    echo "$pkg: ${v:-not found}"
done
echo "gms apk: $(bounded 8 pm path com.google.android.gms 2>/dev/null | head -1 | sed 's/^package://')"
# PIF/Native + PIF/Java are PlayIntegrityFork's logcat tags; these lines are the
# only proof the spoof landed inside GMS (the dex is loaded in-memory, so
# /proc/maps shows nothing). 0 = restart gms.unstable and re-collect.
echo "PIF lines in recent logcat: $(bounded 10 logcat -d -t 3000 2>/dev/null | grep -cE '[^A-Za-z]PIF[/: ]')"

sec "TEE / daemon processes"
# The daemon file is only a launcher: it execs into app_process under the engine's
# own process name, so it never shows up as "daemon" itself.
echo "attestation engine: ${ATTEST_NAME:-TEESimulator-RS} (process: $ENGINE_PROC)"
for proc in "$ENGINE_PROC" supervisor; do
    echo "$proc: $(pidof "$proc" 2>/dev/null || echo 'not running')"
done
_asw_pid=$(cat "${AS_TMP:-$CFG/nobi/tmp}/aswatcher.pid" 2>/dev/null | tr -cd '0-9')
if [ -n "$_asw_pid" ] && [ -d "/proc/$_asw_pid" ] && tr '\0' ' ' < "/proc/$_asw_pid/cmdline" 2>/dev/null | grep -q 'aswatcher\.sh'; then
    echo "aswatcher.sh: $_asw_pid"
else
    echo "aswatcher.sh: not running"
fi
if command -v attest_alive >/dev/null 2>&1; then
    attest_alive 2>/dev/null && echo "engine alive (attest_alive): yes" || echo "engine alive (attest_alive): NO"
fi
KP=$(pidof keystore2 2>/dev/null | awk '{print $1}')
KS_NAME="keystore2"
if [ -z "$KP" ]; then
    KP=$(pidof keystore 2>/dev/null | awk '{print $1}')
    [ -n "$KP" ] && KS_NAME="keystore"
fi
echo "$KS_NAME pid: ${KP:-NOT RUNNING}"
[ -n "$KP" ] && echo "injected into $KS_NAME: $(grep -oE '[^ ]*(TEESimulator|TrickyStoreOSS|teesim|tricky_store|inject)[^ ]*' "/proc/$KP/maps" 2>/dev/null | sort -u | tr '\n' ' ' | grep . || echo 'NOTHING (engine lib not mapped)')"
echo "--- process ages (a keystore younger than the engine lost its injection)"
ps -A -o PID,ELAPSED,NAME 2>/dev/null | grep -E 'keystore2?|TEESimulator|supervisor|aswatcher|gms\.unstable|com\.android\.vending$' \
    || ps -A 2>/dev/null | grep -E 'keystore2?|TEESimulator|gms\.unstable'
getprop 2>/dev/null | grep -E '^\[(init\.svc\.keystore2?|init\.svc\.[^]]*key(mint|master)[^]]*|ro\.hardware\.keystore[^]]*)\]'

sec "Spoofed fingerprint (safe to share)"
# engine.sh points directly to PlayIntegrityFork's custom.pif.prop in the module
# dir (what Zygisk actually reads). The copy in /data/adb/tricky_store is only
# for display — showing that one hid every
# "fetched but never landed" case. Hash every copy so a mismatch is visible.
echo "effective spoof flags (defaults + spoof.conf): $(engine_spoof_kv 2>/dev/null || echo n/a)"
ZP=""
for f in $(engine_pif_targets 2>/dev/null) "$CFG/pif.prop" /data/adb/pif.prop; do
    [ -f "$f" ] || continue
    [ -z "$ZP" ] && ZP="$f"
    echo "$(sha < "$f" | cut -c1-12)  $(TZ=UTC stat -c '%y %s' "$f" 2>/dev/null)  $f"
done
if [ -n "$ZP" ] && [ -s "$ZP" ]; then echo "--- $ZP"; cat "$ZP"; else echo "no fingerprint prop file present"; fi
echo "--- spoof.conf (user overrides)"; if [ -s "$AS_SPOOF" ]; then cat "$AS_SPOOF"; else echo "none"; fi

sec "Security patch coherence (DEVICE-but-not-STRONG cause #1)"
echo "security_patch.txt: $(cat "$CFG/security_patch.txt" 2>/dev/null || echo MISSING)"
echo "fingerprint SECURITY_PATCH: $([ -n "$ZP" ] && sed -n 's/^SECURITY_PATCH=//p' "$ZP" | head -1)"
props ro.build.version.security_patch ro.vendor.build.security_patch ro.system.build.version.security_patch
echo "spoof patch props: $(as_on spoof_patch_props && echo on || echo 'OFF (user opt-out)')"

sec "Keybox (metadata only — contents withheld)"
KB="$CFG/keybox.xml"
if [ -s "$KB" ]; then
    echo "path: $KB"
    ls -l "$KB" 2>/dev/null
    echo "size: $(wc -c < "$KB") bytes"
    echo "sha256: $(sha < "$KB" | awk '{print $1}')"
    echo "looks-like-keybox: $(head -c 4096 "$KB" | grep -qiE '<[Kk]eybox|<AndroidAttestation' && echo yes || echo NO)"
    echo "certs: $(grep -o '<Certificate' "$KB" | wc -l | tr -d " ")  privkeys: $(grep -o '<PrivateKey' "$KB" | wc -l | tr -d " ")  algos: $(grep -oE 'algorithm="[a-z]+"' "$KB" | sort -u | tr '\n' ' ') keyboxes: $(grep -oE '<NumberOfKeyboxes>[0-9]+' "$KB" | tr -dc '0-9')"
    echo "custom-keybox mode: $(as_on custom_keybox && echo on || echo off)"
    # The hash above is what tells a support reader whether this is the demo
    # keybox customize.sh seeds on a fresh install (compare with the one in the
    # module zip) or the fetched one — the Network section below shows whether
    # the fetch can even reach the mirror from this device.
    echo "per-app keyboxes (names only): $(ls "$CFG"/*.xml 2>/dev/null | grep -v '/keybox.xml$' | sed 's|.*/||' | tr '\n' ' ' | grep . || echo none)"
else
    echo "no keybox.xml present"
fi

sec "Target list (count + core/detector entries)"
if [ -s "$CFG/target.txt" ]; then
    _tgt_total=$(grep -cvE '^[[:space:]]*$' "$CFG/target.txt")
    _core_re='^(com\.google\.android\.gms|com\.android\.vending|com\.google\.android\.gsf|gr\.nikolasspyr\.integritycheck|io\.github\.vvb2060\.keyattestation|com\.eltavine\.duckdetector|com\.henrikherzig\.playintegritychecker|rikka\.safetynetchecker|icu\.nullptr\.nativetest|com\.scottyab\.rootbeer\.sample|com\.anu\.developers3k\.rootchecker|com\.joeykrim\.rootcheck)([!?]?)$'
    _core_cnt=$(grep -E "$_core_re" "$CFG/target.txt" 2>/dev/null | wc -l | tr -d ' ')
    _other_cnt=$((_tgt_total - ${_core_cnt:-0}))
    [ "$_other_cnt" -lt 0 ] && _other_cnt=0
    echo "apps: $_tgt_total (non-core app names redacted: $_other_cnt)"
    grep -E "$_core_re" "$CFG/target.txt" 2>/dev/null || true
    # build_target_txt.sh forces these three; missing = the keybox never applies to GMS.
    echo "--- Play Integrity core entries"
    grep -nE '^(com\.google\.android\.gms|com\.android\.vending|com\.google\.android\.gsf)' "$CFG/target.txt" || echo "GMS/Vending/GSF NOT in target.txt"
    echo "per-app keybox sections: $(grep -c '^\[' "$CFG/target.txt")"
else
    echo "no target.txt"
fi

sec "Config dir"
ls -la "$CFG" 2>/dev/null
echo "--- ours ($AS_DIR)"
ls -la "$AS_DIR" 2>/dev/null
echo "--- settings (effective value: stored, else default)"
sh "$MODDIR/as_store.sh" dump 2>/dev/null | sed -E \
    -e 's/github_repo=.+/github_repo=[PROTECTED]/' \
    -e 's/github_token=.+/github_token=[PROTECTED]/' \
    -e 's/keybox_api_key=.+/keybox_api_key=[PROTECTED]/' \
    -e 's/keybox_url=.+/keybox_url=[PROTECTED]/' \
    -e 's/([?&]secret=)[^&[:space:]]+/\1[REDACTED]/g'
echo "--- state"
cat "$AS_STATE" 2>/dev/null || echo "none"
echo "custom packages: $(grep -cvE '^[[:space:]]*$' "$AS_PKGS" 2>/dev/null || echo 0)"
echo "per-app map entries: $(grep -cvE '^[[:space:]]*$' "$AS_APPS" 2>/dev/null || echo 0)"

sec "Network (most keybox/fingerprint failures are here)"
# raw IP reachability — no DNS involved
for ip in 1.1.1.1 8.8.8.8; do
    if bounded 4 ping -c1 -W2 "$ip" >/dev/null 2>&1; then echo "ping $ip: ok"; else echo "ping $ip: FAIL"; fi
done
# DNS: can the keybox host be resolved? Resolver often comes up late on some
# AOSP ROMs, which is what leaves them with no keybox on first boot. (getent
# does not exist on Android; busybox nslookup has no timeout of its own.)
HOST=$(echo "$KEY_HOST" | sed -e 's#^[a-z]*://##' -e 's#/.*##' -e 's#:.*##')
LOG_HOST="$HOST"
if [ -n "${KEYBOX_BASE_URL:-}" ] || [ -n "$_cfg_url" ]; then
    LOG_HOST="[CUSTOM_HOST]"
fi
if [ -n "$BB" ] && bounded 6 "$BB" nslookup "$HOST" >/dev/null 2>&1; then
    echo "dns $LOG_HOST: ok (via nslookup)"
elif bounded 6 ping -c1 -W2 "$HOST" >/dev/null 2>&1; then
    echo "dns $LOG_HOST: ok (via ping)"
else
    echo "dns $LOG_HOST: FAIL — cannot resolve (resolver not up / blocked)"
fi
# actual keybox fetch, one attempt per engine, with timing — shows which
# downloader works on this ROM and how long it takes. Each downloader's -T is
# an IDLE timeout, so the outer cap is what keeps a dead route from hanging us.
NT="$AS_TMP/netcheck.$$"; [ -d "$AS_TMP" ] || NT="/data/local/tmp/.asnetcheck.$$"
mkdir -p "$NT"; chmod 700 "$NT" 2>/dev/null; trap 'rm -rf "$NT"' EXIT INT TERM
test_engine() {
    _name="$1"; shift
    _t0=$(date +%s 2>/dev/null)
    rm -f "$NT/out"
    bounded 8 "$@" >/dev/null 2>&1
    _t1=$(date +%s 2>/dev/null)
    if [ -s "$NT/out" ]; then
        echo "$_name: ok ($(wc -c < "$NT/out") bytes, ~$((_t1 - _t0))s)"
    else
        echo "$_name: FAIL (~$((_t1 - _t0))s)"
    fi
}
if [ -n "$_cfg_apikey" ] && [ "$KURL" = "$_cfg_url" ]; then
    [ -n "$BB" ] && test_engine "busybox-wget" "$BB" wget -q -T 5 --header="X-API-Key: $_cfg_apikey" -O "$NT/out" "$KURL"
    if command -v curl >/dev/null 2>&1; then
        _esc_ak=$(printf '%s' "$_cfg_apikey" | sed 's/\\/\\\\/g; s/"/\\"/g')
        ( umask 077 && printf 'header = "X-API-Key: %s"\n' "$_esc_ak" > "$NT/curl.cfg" )
        test_engine "curl       " curl -fsSL --connect-timeout 5 --max-time 8 -K "$NT/curl.cfg" -o "$NT/out" "$KURL"
        rm -f "$NT/curl.cfg"
        unset _esc_ak
    fi
    command -v wget >/dev/null 2>&1 && test_engine "wget       " wget -q -T 5 --header="X-API-Key: $_cfg_apikey" -O "$NT/out" "$KURL"
else
    [ -n "$BB" ] && test_engine "busybox-wget" "$BB" wget -q -T 5 -O "$NT/out" "$KURL"
    command -v curl >/dev/null 2>&1 && test_engine "curl       " curl -fsSL --connect-timeout 5 --max-time 8 -o "$NT/out" "$KURL"
    command -v wget >/dev/null 2>&1 && test_engine "wget       " wget -q -T 5 -O "$NT/out" "$KURL"
fi
echo "last-good engine (cached): $(st_get kb_engine || echo none)"
rm -rf "$NT"; trap - EXIT INT TERM

sec "Module logs on disk"
# logcat_cleanup.sh silences our own logcat tags at the source
# (persist.log.tag.Nobi_Integrity_Fix*=S) unless logcat_cleanup=0 is set, so the
# logcat section below normally has NO Nobi_Integrity_Fix lines by design — the
# on-disk copies are where the boot / hourly / watchdog messages live.
for t in Nobi_Integrity_Fix Nobi_Integrity_Fix-boot Nobi_Integrity_Fix-hourly; do echo "persist.log.tag.$t=$(getprop "persist.log.tag.$t")"; done
echo "--- autopif.log (fingerprint fetch)"; tail_or autopif.log "$AS_LOGS/autopif.log" 40
echo "--- action-boot.log (first-boot Action)"; tail_or action-boot.log "$AS_LOGS/action-boot.log" 60
echo "--- action-reset.log (Reset to defaults)"; tail_or action-reset.log "$AS_LOGS/action-reset.log" 40
echo "--- cleanup.log"; tail_or cleanup.log "$AS_LOGS/cleanup.log" 60

sec "SELinux denials / crashes around keystore"
# sepolicy.rule grants keystore access to /data/adb; a denial here means the
# rule was not applied and the engine cannot read the keybox.
bounded 8 dmesg 2>/dev/null | grep -E 'avc: *denied' | grep -E 'keystore|tricky_store|teesim|TEESimulator|TrickyStoreOSS|adb_data_file|shell_data_file|zygisk|app_process|ptrace' | tail -30
bounded 8 logcat -d -b crash -t 200 2>/dev/null | grep -iE 'keystore2|TEESimulator|TrickyStoreOSS|teesim|gms' | tail -30
echo "recent tombstones: $(ls -t /data/tombstones 2>/dev/null | head -3 | tr '\n' ' ' | grep . || echo none)"

sec "logcat (our tags, last 200 lines)"
# -t 3000 reads only the tail of the ring buffer; a full `logcat -d` dump can be
# tens of MB and takes seconds, which is most of the button's perceived lag.
# PIF/Native + PIF/Java are PlayIntegrityFork's tags (plus generic PIF fallback).
bounded 10 logcat -d -t 3000 2>/dev/null | grep -iE 'Nobi_Integrity_Fix|TEESimulator|TrickyStoreOSS|tricky_store|aswatcher|libinject|PlayIntegrity|[^A-Za-z]PIF[/: ]' | tail -200

sec "dmesg (our tags)"
bounded 8 dmesg 2>/dev/null | grep -iE 'TEESimulator|TrickyStoreOSS|tricky_store|aswatcher' | tail -40

sec "Bootloop Guard & Crash Forensics"
if [ -f "$AS_DIR/boot_guard" ]; then
    echo "--- boot_guard state"
    cat "$AS_DIR/boot_guard" 2>/dev/null
else
    echo "boot_guard: none"
fi
echo "--- boot_trace.log"; tail_or boot_trace.log "$AS_LOGS/boot_trace.log" 60
echo "--- boot_trace.prev.log"; tail_or boot_trace.prev.log "$AS_LOGS/boot_trace.prev.log" 60
echo "--- tee_daemon.log"; tail_or tee_daemon.log "$AS_LOGS/tee_daemon.log" 60
echo "--- tee_daemon.prev.log"; tail_or tee_daemon.prev.log "$AS_LOGS/tee_daemon.prev.log" 60
_latest_cr=$(ls -t "$AS_DIR/crash_reports"/crash_*.log 2>/dev/null | head -n 1)
echo "--- latest crash report (${_latest_cr:-none})"
[ -s "$_latest_cr" ] && tail -n 120 "$_latest_cr" 2>/dev/null || echo "crash_report: none"

echo ""
echo "===== end ====="
} | {
    _tok=$(command -v as_get >/dev/null 2>&1 && as_get github_token 2>/dev/null)
    _repo_norm=$(printf '%s' "$_cfg_repo" | sed -E 's#^https?://github\.com/##; s#/+$##; s#\.git$##; s#/+$##')
    _url_base=$(printf '%s' "$_cfg_url" | sed -E 's/[?#].*$//')
    _url_host=$(printf '%s' "$_cfg_url" | sed -E 's#^[a-zA-Z]+://##; s#/.*$##; s#:.*$##')
    case "$_url_host" in
        github.com|raw.githubusercontent.com|api.github.com|gitlab.com|android.googleapis.com|"") _url_host="" ;;
    esac
    CL_AK="$_cfg_apikey" CL_TK="$_tok" CL_URL="$_cfg_url" CL_URL_BASE="$_url_base" CL_URL_HOST="$_url_host" CL_REPO="$_cfg_repo" CL_REPO_NORM="$_repo_norm" awk '
        function redact_all(line, sec, rep, minlen,   out, slen, idx) {
            slen = length(sec)
            if (minlen < 1) minlen = 6
            if (slen < minlen) return line
            out = ""
            while ((idx = index(line, sec)) > 0) {
                out = out substr(line, 1, idx - 1) rep
                line = substr(line, idx + slen)
            }
            return out line
        }
        function redact_url_base(line, base, rep,   out, blen, idx, rest, endlen) {
            blen = length(base)
            if (blen < 8) return line
            out = ""
            while ((idx = index(line, base)) > 0) {
                out = out substr(line, 1, idx - 1) rep
                rest = substr(line, idx + blen)
                if (substr(rest, 1, 1) == "?" || substr(rest, 1, 1) == "#") {
                    if (match(rest, /[[:space:]'\''"),]/)) {
                        rest = substr(rest, RSTART)
                    } else {
                        rest = ""
                    }
                }
                line = rest
            }
            return out line
        }
        BEGIN {
            ak = ENVIRON["CL_AK"]
            tk = ENVIRON["CL_TK"]
            cu = ENVIRON["CL_URL"]
            cb = ENVIRON["CL_URL_BASE"]
            ch = ENVIRON["CL_URL_HOST"]
            rp = ENVIRON["CL_REPO"]
            rn = ENVIRON["CL_REPO_NORM"]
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
            $0 = redact_all($0, ak, "[REDACTED_API_KEY]", 6)
            $0 = redact_all($0, tk, "[REDACTED_TOKEN]", 6)
            $0 = redact_all($0, cu, "[REDACTED_URL]", 8)
            $0 = redact_url_base($0, cb, "[REDACTED_URL]")
            $0 = redact_all($0, ch, "[CUSTOM_HOST]", 4)
            $0 = redact_all($0, rp, "[REDACTED_REPO]", 3)
            $0 = redact_all($0, rn, "[REDACTED_REPO]", 3)
            print
        }
    '
} | sed -E \
    -e 's/([?&]([Ss][Ee][Cc][Rr][Ee][Tt]|[Aa][Pp][Ii]_?[Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss]_?[Tt][Oo][Kk][Ee][Nn]|[Aa][Uu][Tt][Hh]_?[Tt][Oo][Kk][Ee][Nn]|[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Ss][Ii][Gg])=)[^&[:space:]'\''"]+/\1[REDACTED]/g' \
    -e 's#(https?://)[^/@[:space:]'\''"]+:[^/@[:space:]'\''"]+@#\1[REDACTED]@#g' \
    -e 's/(([Pp][Rr][Oo][Xx][Yy]-)?[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]|[Xx]-[Aa][Pp][Ii]-[Kk][Ee][Yy]|[Xx]-[Aa][Uu][Tt][Hh]-[Tt][Oo][Kk][Ee][Nn]|([Ss][Ee][Tt]-)?[Cc][Oo][Oo][Kk][Ii][Ee]):[[:space:]]*[^"'\''}]+/\1: [REDACTED]/g' \
    -e 's/(^|[^A-Za-z0-9_])(["'\'']?([Aa][Cc][Cc][Ee][Ss][Ss]_?[Tt][Oo][Kk][Ee][Nn]|[Aa][Uu][Tt][Hh]_?[Tt][Oo][Kk][Ee][Nn]|[Aa][Pp][Ii]_?[Kk][Ee][Yy]|[Cc][Ll][Ii][Ee][Nn][Tt]_?[Ss][Ee][Cc][Rr][Ee][Tt]|[Gg][Ii][Tt][Hh][Uu][Bb]_?[Tt][Oo][Kk][Ee][Nn]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Ss][Ii][Gg])["'\'']?[[:space:]]*[:=][[:space:]]*["'\'']?)[^[:space:]&"'\'',;}]+/\1\2[REDACTED]/g' \
    -e 's/ghp_[A-Za-z0-9_]+/ghp_[REDACTED]/g' \
    -e 's/github_pat_[A-Za-z0-9_]+/github_pat_[REDACTED]/g' \
    -e 's/kbh_[A-Za-z0-9_-]+/kbh_[REDACTED]/g' > "$OUT" 2>&1

chmod 640 "$OUT" 2>/dev/null
# leave a pointer to the newest log so the WebUI can launch this detached (no UI
# freeze) and poll for the path instead of waiting on the whole run.
st_set last_log "$OUT"
echo "$OUT"
