#!/system/bin/sh
MODDIR="${0%/*}"
MODPATH="$MODDIR"
cd "$MODDIR"

# Probe in a subshell first: under mksh / toybox sh the option is unknown and a
# bare `set +o standalone` is a fatal special-builtin error (see action.sh).
(set +o standalone) 2>/dev/null && set +o standalone
unset ASH_STANDALONE

[ -f "$MODDIR/common_func.sh" ] && . "$MODDIR/common_func.sh"
# Settings, state and logs: one directory, one key=value file (see as_store.sh).
[ -f "$MODDIR/as_store.sh" ] && . "$MODDIR/as_store.sh"
# A redirect into an unset $AS_LOGS would write to the filesystem root, so the
# path is pinned here even in the impossible case that the file is missing.
: "${AS_LOGS:=/data/adb/tricky_store/nobi/logs}"
mkdir -p "$AS_LOGS" 2>/dev/null

# --- Play Integrity engine adapter ---
# engine.sh encapsulates prop paths and spoof flags cleanly away from service.sh.
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"

if [ -f "$MODDIR/boot_guard.sh" ]; then
    . "$MODDIR/boot_guard.sh"
    if bg_is_tripped; then
        bg_log "service.sh skipped (Bootloop Guard auto-disabled module)"
        {
            while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done
            bg_mirror_sdcard >/dev/null 2>&1 || :
        } &
        exit 0
    fi
    bg_stage "[07] service_start"
fi

if [ -f "$MODDIR/engine.sh" ]; then
    . "$MODDIR/engine.sh"
else
    log -t "Nobi_Integrity_Fix" "engine.sh missing — no fingerprint handling this boot"
    engine_autopif()       { return 1; }
    engine_install_pif()   { return 1; }
    engine_enforce_spoof() { return 0; }
    ENGINE=none
fi

# --- Attestation engine adapter (TEESimulator-RS | TrickyStoreOSS) -----------
# build.sh overlays exactly one attest.sh; the daemon start/liveness below go
# through it. Fall back to the TEESimulator pattern if it is somehow missing.
if [ -f "$MODDIR/attest.sh" ]; then
    . "$MODDIR/attest.sh"
else
    attest_early() { return 1; }
    attest_start() { "$MODDIR/supervisor" "$MODDIR/daemon" "$MODDIR" & }
    attest_alive() { pidof TEESimulator >/dev/null 2>&1 || pidof daemon >/dev/null 2>&1; }
fi

# Engines that hijack keystore2 (TrickyStoreOSS) must start at the service stage,
# before sys.boot_completed — a late start misses the injection window and the
# daemon crash-loops with EBADF. Engines that don't (TEESimulator) return false
# here and are started after the boot-completed wait below.
#
# TrickyStoreOSS reads the verified-boot state when building the attestation
# rootOfTrust. The lock-state props are otherwise only asserted in the late
# block below (after boot_completed), so an early start could read the raw
# ORANGE/unlocked values. Pin the rootOfTrust-relevant props here first so the
# daemon reads green/locked; the late block re-asserts them for OEMs that reset
# them during boot.
if attest_early 2>/dev/null; then
    resetprop_if_diff ro.boot.verifiedbootstate green
    resetprop_if_diff vendor.boot.verifiedbootstate green
    resetprop_if_diff ro.boot.vbmeta.device_state locked
    resetprop_if_diff vendor.boot.vbmeta.device_state locked
    resetprop_if_diff ro.boot.flash.locked 1
    resetprop_if_diff ro.secureboot.lockstate locked
    resetprop_if_diff ro.boot.veritymode enforcing
    resetprop_if_diff vendor.boot.veritymode enforcing
    attest_start
fi

# --- Recovery mode guard ---
resetprop_if_match ro.boot.mode recovery unknown
resetprop_if_match ro.bootmode recovery unknown
resetprop_if_match ro.boot.bootmode recovery unknown
resetprop_if_match vendor.boot.mode recovery unknown
resetprop_if_match vendor.boot.bootmode recovery unknown

# --- SELinux enforcement ---
resetprop_if_diff ro.boot.selinux enforcing
if ! ${SKIPDELPROP:-false}; then
    delprop_if_exist ro.build.selinux 2>/dev/null || true
fi
if [ "$(toybox cat /sys/fs/selinux/enforce 2>/dev/null)" = "0" ]; then
    chmod 640 /sys/fs/selinux/enforce
    chmod 440 /sys/fs/selinux/policy
fi

# --- Late properties (after boot_completed) — required for some OEMs ---
{
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 1; done

# Verified-boot / bootloader-lock fingerprint
resetprop_if_diff ro.secureboot.lockstate locked
resetprop_if_diff ro.boot.flash.locked 1
resetprop_if_diff ro.boot.realme.lockstate 1
resetprop_if_diff ro.boot.vbmeta.device_state locked
resetprop_if_diff vendor.boot.verifiedbootstate green
resetprop_if_diff ro.boot.verifiedbootstate green
resetprop_if_diff ro.boot.veritymode enforcing
resetprop_if_diff vendor.boot.veritymode enforcing
resetprop_if_diff vendor.boot.vbmeta.device_state locked
resetprop_if_diff sys.oem_unlock_allowed 0
resetprop_if_diff ro.boot.warranty_bit 0
resetprop_if_diff ro.warranty_bit 0
resetprop_if_diff ro.secure 1
resetprop_if_diff ro.debuggable 0
resetprop_if_diff ro.adb.secure 1
resetprop_if_diff service.adb.root 0
resetprop_if_diff ro.boot.vbmeta.invalidate_on_error yes

# --- LineageOS prop scrub (hide derivative-ROM markers from PI checks) ---
# Low-risk cosmetic strips (vendor name prefix, Aperture camera package list)
# run always — they don't affect any Settings UI. The riskier deletes that can
# break ROM features are gated behind the opt-in hide_rom_markers flag.
LV=$(getprop ro.product.vendor.name 2>/dev/null)
case "$LV" in
    lineage_*) resetprop -n ro.product.vendor.name "${LV#lineage_}" ;;
esac
for LP in vendor.camera.aux.packagelist persist.vendor.camera.privapp.list; do
    LCV=$(getprop "$LP" 2>/dev/null)
    case "$LCV" in
        *org.lineageos.aperture*)
            LCV=$(echo "$LCV" | sed -e 's/,org\.lineageos\.aperture//g' \
                                    -e 's/org\.lineageos\.aperture,//g' \
                                    -e 's/^org\.lineageos\.aperture$//')
            resetprop -n "$LP" "$LCV"
            ;;
    esac
done
# Lineage Health HAL: LineageOS Settings shows the "Fast charging" / charging
# control toggles only when init.svc.vendor.lineage_health reports "running";
# deleting the prop makes Settings believe the HAL is down and HIDES the whole
# toggle (reported on LineageOS — the fast-charging switch disappears). The
# "lineage" in the prop name is a PI tell, but PI doesn't read init.svc.*, so
# dropping it costs the user a real feature for no integrity gain. Preserve by
# Opt-in only: hide_rom_markers=1 in nobi/config.
as_on hide_rom_markers && \
    resetprop --delete init.svc.vendor.lineage_health 2>/dev/null

# ProjectInfinity-X (Android 16/17) moved its PI spoof to Settings.Secure, which
# resetprop at post-fs-data cannot reach. Clear it now that the Settings provider
# is up. The script self-gates on rom_spoof_block + ROM detection and backs up any
# value it clears (uninstall.sh restores it).
[ -s "$MODPATH/rom_spoof_block.sh" ] && sh "$MODPATH/rom_spoof_block.sh" settings 2>/dev/null

# --- DenyList: add the Google Play stack (entries only; never enforcement) ---
# Runs after boot_completed so the packages are registered. denylist.sh is a
# no-op unless denylist_gms is on, the manager is Magisk, and enforcement is off.
[ -f "$MODDIR/denylist.sh" ] && sh "$MODDIR/denylist.sh" 2>/dev/null
}&

# Module author check removed

# --- Conflict re-scan on every boot ---
# A user can install a conflicting module AFTER they've installed Nobi_Integrity_Fix
# (the install-time scan in customize.sh only fires once). Re-run the same
# disable-known-conflicts pass at every boot so a fresh install of e.g.
# playintegrityfix doesn't silently break our hooks.
if [ -s "$MODDIR/conflict_scan.sh" ]; then
    command -v bg_stage >/dev/null 2>&1 && bg_stage "[08] conflict_scan"
    MODPATH="$MODDIR" sh "$MODDIR/conflict_scan.sh" >/dev/null 2>&1
    n=$?
    [ "$n" -gt 0 ] && log -t "Nobi_Integrity_Fix" "disabled $n conflicting module(s) at boot"
fi

# --- Wait for boot, then start TEE simulator ---
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done
command -v bg_stage >/dev/null 2>&1 && bg_stage "[09] boot_completed_props"

# Kill stale module-owned daemon/supervisor processes without touching unrelated system daemons.
_kill_mod_proc() {
  _name="$1"
  for _kp in $(pidof "$_name" 2>/dev/null); do
    if [ -r "/proc/$_kp/cmdline" ]; then
      _cmd=$(tr '\0' ' ' < "/proc/$_kp/cmdline" 2>/dev/null)
      case "$_name" in
        TEESimulator|TrickyStoreOSS) kill -9 "$_kp" 2>/dev/null || : ;;
        *)
          case "$_cmd" in
            *"$MODDIR"*|*/tricky_store/*|*TEESimulator*|*TrickyStoreOSS*)
              kill -9 "$_kp" 2>/dev/null || : ;;
          esac ;;
      esac
    fi
  done
}

# Kill stale TEE processes from a previous service run (skip if attest_early already started it).
if ! attest_early 2>/dev/null; then
  for proc in supervisor daemon TEESimulator; do
    _kill_mod_proc "$proc"
  done
fi

# Start the attestation daemon if it isn't alive yet.
command -v bg_stage >/dev/null 2>&1 && bg_stage "[10] attest_start"
if ! attest_alive 2>/dev/null; then
    attest_start
fi

# Confirm device settled safely (~20s after boot_completed + TEE start) before clearing boot_guard
if command -v bg_mark_settled >/dev/null 2>&1; then
    {
        sleep 20
        if ! bg_is_tripped; then
            bg_mark_settled
        fi
    } &
fi

# --- aswatcher shell daemon (target.txt + conflict monitor) ---
_aswatcher_alive() {
    _pf="${AS_TMP:-/data/adb/tricky_store/nobi/tmp}/aswatcher.pid"
    [ -s "$_pf" ] || return 1
    _wp=$(cat "$_pf" 2>/dev/null | tr -cd '0-9')
    [ -n "$_wp" ] && [ -d "/proc/$_wp" ] && tr '\0' ' ' < "/proc/$_wp/cmdline" 2>/dev/null | grep -q 'aswatcher\.sh'
}
if [ -f "$MODDIR/aswatcher.sh" ]; then
    {
        sleep 5
        MODPATH="$MODDIR" sh "$MODDIR/aswatcher.sh" daemon >/dev/null 2>&1 </dev/null &
        log -t "Nobi_Integrity_Fix" "aswatcher.sh launched"
    } &
fi

# --- Anti-detection hardening ---
# Runs after TEE, aswatcher, and Bootloop Guard settle checks complete.
{
    sleep 25  # let bg_mark_settled (~20s) preserve any boot-time crash traces first

    # Suppress our log tags + scrub ANR/tombstone traces (self-daemonizes).
    if as_on logcat_cleanup && [ -f "$MODDIR/logcat_cleanup.sh" ]; then
        MODPATH="$MODDIR" sh "$MODDIR/logcat_cleanup.sh" >/dev/null 2>&1 &
    fi
} &

# --- VBMeta digest (deferred, bounded) ---
# After a bootloader unlock ro.boot.vbmeta.digest reads 0000…, which boot-hash
# detectors flag. Resolve a valid 64-hex digest with a priority chain:
#   1. a valid non-zero value the bootloader already reports -> keep it (real).
#   2. our cached value (state key 'boot_hash') -> stable across boots, and skips
#      re-reading the partition (that read can stall early boot on some Xiaomis).
#   3. sha256 of the vbmeta partition -> deterministic from THIS device, so it is
#      stable every boot; computed once, then cached.
{
sleep 60
_valid_hash() {   # 64 hex chars, not all zero
    case "$1" in ''|*[!0-9a-fA-F]*) return 1 ;; esac
    [ "${#1}" -eq 64 ] || return 1
    case "$1" in *[!0]*) return 0 ;; *) return 1 ;; esac
}
_cur=$(resetprop ro.boot.vbmeta.digest 2>/dev/null | tr 'A-F' 'a-f' | tr -d ' \t\r\n')
if ! _valid_hash "$_cur"; then
    _bh=""
    _bdate=$(getprop ro.build.date.utc 2>/dev/null | tr -d ' \t\r\n')
    if command -v st_get >/dev/null 2>&1; then
        _cached_build=$(st_get boot_hash_build | tr -d ' \t\r\n')
        if [ -z "$_bdate" ] || [ "$_cached_build" = "$_bdate" ]; then
            _cached=$(st_get boot_hash | tr 'A-F' 'a-f' | tr -d ' \t\r\n')
            _valid_hash "$_cached" && _bh="$_cached"
        fi
    fi
    if [ -z "$_bh" ]; then
        if [ -s "$MODDIR/vbmeta_digest.sh" ]; then
            _calc=$(sh "$MODDIR/vbmeta_digest.sh" 2>/dev/null | tr 'A-F' 'a-f' | tr -d ' \t\r\n')
            _valid_hash "$_calc" && _bh="$_calc"
        fi
        if [ -z "$_bh" ]; then
            for p in /dev/block/by-name/vbmeta /dev/block/by-name/vbmeta_a /dev/block/bootdevice/by-name/vbmeta; do
                [ -e "$p" ] && VBMETA_BLK="$p" && break
            done
            if [ -n "$VBMETA_BLK" ]; then
                _calc=$(dd if="$VBMETA_BLK" bs=4096 count=16 2>/dev/null | sha256sum 2>/dev/null | cut -d' ' -f1 | tr -d ' \t\r\n')
                _valid_hash "$_calc" && _bh="$_calc"
            fi
        fi
    fi
    if _valid_hash "$_bh"; then
        if command -v st_set >/dev/null 2>&1; then
            st_set boot_hash "$_bh"
            [ -n "$_bdate" ] && st_set boot_hash_build "$_bdate"
        fi
        resetprop -n ro.boot.vbmeta.digest "$_bh"
        log -t "Nobi_Integrity_Fix" "VBMeta digest set: $(printf '%s' "$_bh" | cut -c1-16)... (resolved)"
    fi
fi
}&

# --- Housekeeping in background ---
{
    sleep 3
    # Remove stale temp markers if any, without touching user directories
    rm -f /sdcard/.twrps 2>/dev/null
}&

# --- TEESimulator + aswatcher watchdog ---
# Polls every 120s right after boot, then steps back to 300s once daemons prove stable.
{
    _wd_wait=120
    _wd_ok=0
    _wd_crash_n=0
    _wd_reported=0
    while true; do
        sleep "$_wd_wait"
        _wd_restarted=0
        if ! attest_alive; then
            log -t "Nobi_Integrity_Fix" "attestation daemon died, restarting..."
            _wd_crash_n=$((_wd_crash_n + 1))
            if [ "$_wd_crash_n" -ge 3 ] && [ "$_wd_reported" = "0" ] && command -v bg_collect_crash >/dev/null 2>&1; then
                bg_collect_crash "daemon_watchdog" "$_wd_crash_n" >/dev/null 2>&1
                bg_mirror_sdcard >/dev/null 2>&1 || :
                _wd_reported=1
            fi
            _kill_mod_proc supervisor
            attest_start
            _wd_restarted=1
        fi
        if [ -f "$MODDIR/aswatcher.sh" ] && ! _aswatcher_alive; then
            log -t "Nobi_Integrity_Fix" "aswatcher died, restarting..."
            MODPATH="$MODDIR" sh "$MODDIR/aswatcher.sh" daemon >/dev/null 2>&1 </dev/null &
            _wd_restarted=1
        fi
        if [ "$_wd_restarted" = "1" ]; then
            _wd_ok=0
            _wd_wait=120
        else
            _wd_ok=$((_wd_ok + 1))
            [ "$_wd_ok" -ge 3 ] && _wd_wait=300
        fi
    done
}&

# --- First-boot auto-action (once per install) ---------------------------
# One automatic press of [Action] on the FIRST boot after install, so a fresh
# install lands STRONG without the user ever opening the WebUI. First boot only
# on purpose — a plain reboot does NOT re-run it; ongoing refresh is the hourly
# loop's job.
#
# It runs the real action.sh, the exact same path a manual press takes: build
# the target list, fetch the fingerprint with all three sources (native crawl,
# upstream fetcher, then the shipped local props as a guaranteed fallback),
# enforce the STRONG spoof flags, sync the security patch, and restart PI. The
# old inline copy here skipped the target-list build and the local fingerprint
# fallback, so on a first boot where the network crawl wasn't ready yet it left
# no usable fingerprint and the device sat at BASIC until a manual press —
# which is exactly the "first-boot Action doesn't happen" bug. Calling action.sh
# means there is only one copy of that logic and no weaker duplicate to drift.
#
# The .bootstrapped marker lives in MODDIR, which is wiped on uninstall/update,
# so a reinstall re-bootstraps but a reboot doesn't.
if [ ! -f "$MODDIR/.bootstrapped" ]; then
{
    # Wait briefly for GMS startup and network readiness before first-boot Action;
    # bundled fallback profiles keep STRONG working even while offline.
    sleep 5
    j=0
    until ip route get 1.1.1.1 >/dev/null 2>&1 || ping -c1 -W2 1.1.1.1 >/dev/null 2>&1; do
        j=$((j+1)); [ $j -gt 6 ] && break
        sleep 2
    done
    log -t "Nobi_Integrity_Fix-boot" "first boot: auto-pressing Action"

    # Run action.sh under busybox ash: its `set +o standalone` line needs ash,
    # and toybox sh (some ROMs' default) aborts there. Fall back to plain sh
    # (this service already runs under the manager's ash) if no busybox is found.
    BB=""
    for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox \
              /data/adb/modules/busybox-ndk/system/*/busybox; do
        [ -x "$bb" ] && BB="$bb" && break
    done
    if [ -n "$BB" ]; then
        AS_FAST=1 "$BB" sh "$MODDIR/action.sh" >"$AS_LOGS/action-boot.log" 2>&1
    else
        AS_FAST=1 sh "$MODDIR/action.sh" >"$AS_LOGS/action-boot.log" 2>&1
    fi

    touch "$MODDIR/.bootstrapped"
    log -t "Nobi_Integrity_Fix-boot" "first boot: Action done"
}&
fi

# --- Hourly refresh (fingerprint + keybox, each toggle-able from WebUI) --
# The WebUI writes the switches into nobi/config:
#   auto_fp=0      -> skip the fingerprint refresh
#   custom_pif=1   -> user imported a pif; never fetch over it
#   auto_keybox=0  -> skip the keybox fetch
# Keybox-only restarts PI when it actually changed (exit 0); fingerprint
# updates are picked up naturally on the next PI invocation, so we don't
# kick running banking apps for cosmetic refreshes.
{
    export MODPATH="$MODDIR"
    # Interval is user-configurable from the WebUI. Default 1h, floor 60s so a
    # misconfigured 0/-1/garbage can't busy-spin the loop (as_int clamps).
    #
    # The wait is counted in slices rather than slept in one go: `sleep "$(as_int
    # interval_sec)"` read the setting once, at the START of the wait, so turning
    # 60 minutes into 1 still sat out the rest of the hour and the new interval
    # looked like it had been ignored. A slice is at most 60s — the shortest
    # interval that can be set — so a change is picked up within a minute, and
    # the time already waited counts towards the new interval, which makes a
    # shortened one fire at once.
    #
    # The interval is read once, when the wait starts - and the wait is dropped
    # the moment it changes, because whoever writes the setting tells us
    # (as_store.sh's as_notify -> CONT). It is the way nginx handles a changed
    # config: the daemon does not watch the file, `nginx -s reload` tells it.
    # Nothing is polled here, so an idle hour costs exactly one wakeup, as it
    # did before any of this.
    #
    # The sleep runs in the background and is waited on: a shell only runs a
    # trap once the foreground child is done, so a plain `sleep 3600` would
    # swallow the signal for the rest of the hour - the very thing being fixed.
    #
    # A config edited by hand sends no signal; `sh as_store.sh reload` does, and
    # without it the change lands on the next cycle.
    RESET=0
    # In a background block $$ is the PARENT shell's pid and `sh -c 'echo $PPID'`
    # answers for whichever shell the command substitution forked - both name the
    # wrong process, and the signal then goes to a shell with no trap for it. The
    # first field of /proc/self/stat is read by a builtin in THIS process.
    read LOOP_PID _ < /proc/self/stat 2>/dev/null || LOOP_PID=$$
    # the pid plus its start time (a pid on its own is not an identity, the
    # system reuses them), kept as one line in the state file rather than a file
    # of its own
    st_set refresh "$LOOP_PID $(_proc_start "$LOOP_PID")"
    # CONT rather than USR1: should the stored pid ever name something else, the
    # default action for CONT is to carry on, while USR1 terminates.
    #
    # RESET is set only when there IS a wait to interrupt. A signal that arrives
    # while the refresh itself is running has nothing to cancel - the next wait
    # reads the new interval by itself - and leaving the flag set would have made
    # that wait end in a `continue`, silently skipping one whole cycle.
    trap '[ -n "$SLEEP_PID" ] && { RESET=1; kill "$SLEEP_PID" 2>/dev/null; }' CONT
    _kb_fail_streak=0
    while true; do
        _wait_sec=$(as_int interval_sec 86400)
        [ "$_wait_sec" -lt 86400 ] && _wait_sec=86400
        if [ ! -s "$CONFIG_DIR/keybox.xml" ] && [ -f "$MODDIR/.bootstrapped" ] && ! as_on custom_keybox && as_on auto_keybox; then
            case "$_kb_fail_streak" in
                0) _wait_sec=300 ;;
                1) _wait_sec=900 ;;
                2) _wait_sec=3600 ;;
                3) _wait_sec=21600 ;;
                *) _wait_sec=86400 ;;
            esac
        else
            _kb_fail_streak=0
        fi
        sleep "$_wait_sec" &
        SLEEP_PID=$!
        wait "$SLEEP_PID" 2>/dev/null
        SLEEP_PID=""
        if [ "$RESET" = 1 ]; then
            RESET=0          # interval changed: drop this wait, start the new one now
            continue
        fi
        if ! as_on custom_pif && as_on auto_fp && [ "${ENGINE:-none}" != "none" ]; then
            FP_DONE=0
            if [ -s "$MODDIR/pif_native_fetch.sh" ]; then
                sh "$MODDIR/pif_native_fetch.sh" >"$AS_LOGS/autopif.log" 2>&1 && FP_DONE=1
                cat "$AS_LOGS/autopif.log" 2>/dev/null | log -t "Nobi_Integrity_Fix-hourly"
            fi
            if [ "$FP_DONE" = 0 ] && { [ ! -s "$MODDIR/custom.pif.prop" ] || engine_is_legacy_pif "$MODDIR/custom.pif.prop"; }; then
                if [ -s "$MODDIR/pif_fallback_1.prop" ]; then
                    engine_install_pif "$MODDIR/pif_fallback_1.prop" >/dev/null 2>&1 && \
                        cp -f "$MODDIR/pif_fallback_1.prop" "$CONFIG_DIR/pif.prop" 2>/dev/null && FP_DONE=2
                else
                    engine_autopif 2>&1 | log -t "Nobi_Integrity_Fix-hourly" && FP_DONE=3
                fi
            fi
            if [ "$FP_DONE" -gt 0 ]; then
                _hl_pif=""
                for _pf in "$MODDIR/custom.pif.prop" "$MODDIR/pif.prop" "$CONFIG_DIR/pif.prop"; do
                    [ -s "$_pf" ] && { _hl_pif="$_pf"; break; }
                done
                [ "$FP_DONE" = 1 ] && _hl_lbl="Canary Fetch" || _hl_lbl="Pixel Tablet Baseline"
                [ -n "$_hl_pif" ] && engine_sync_pif_state "$_hl_pif" "$_hl_lbl" >/dev/null 2>&1 || :
            fi
            [ -f "$MODDIR/sync_patch.sh" ] && sh "$MODDIR/sync_patch.sh" 2>&1 | log -t "Nobi_Integrity_Fix-hourly"
            # Ensure v1.0.2 spoof flags stay applied after any upstream fetch.
            engine_enforce_spoof
        fi
        if ! as_on custom_keybox && as_on auto_keybox && [ -s "$MODDIR/keybox_fetch.sh" ]; then
            kbout=$(NOBI_NO_KILLPI=1 sh "$MODDIR/keybox_fetch.sh" 2>&1)
            kbrc=$?
            [ -n "$kbout" ] && echo "$kbout" | log -t "Nobi_Integrity_Fix-hourly"
            if [ "$kbrc" = "0" ] || [ -s "$CONFIG_DIR/keybox.xml" ]; then
                _kb_fail_streak=0
            elif [ "$_kb_fail_streak" -lt 4 ]; then
                _kb_fail_streak=$((_kb_fail_streak + 1))
            fi
            if [ "$kbrc" = "0" ]; then
                log -t "Nobi_Integrity_Fix-hourly" "keybox updated, restarting PI"
                as_killpi
            elif [ -s "$MODDIR/keybox_crl.sh" ]; then
                # keybox_fetch.sh already updates CRL state on exit 2 (304 / up to date).
                _kb_rev=$(st_get keybox_revoked 2>/dev/null)
                if [ "$kbrc" != "2" ] && [ "$_kb_rev" != "1" ]; then
                    sh "$MODDIR/keybox_crl.sh" check >/dev/null 2>&1
                    [ "$?" = "10" ] && _kb_rev=1
                fi
                if [ "$_kb_rev" = "1" ]; then
                    log -t "Nobi_Integrity_Fix-hourly" "active keybox revoked in CRL, checking backup..."
                    if sh "$MODDIR/keybox_crl.sh" rotate >/dev/null 2>&1; then
                        log -t "Nobi_Integrity_Fix-hourly" "rotated to unrevoked backup keybox"
                    fi
                fi
            fi
        fi
        # Status — independent of toggles; idempotent module.prop write
        if [ -s "$MODDIR/status_fetch.sh" ]; then
            sh "$MODDIR/status_fetch.sh" hourly 2>&1 | log -t "Nobi_Integrity_Fix-hourly"
        fi
    done
}&
