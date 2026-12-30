#!/system/bin/sh
# Nobi_Integrity_Fix uninstall — Complete Zero-Trace Wipe (Option A)

MODDIR="${0%/*}"
[ -z "$MODDIR" ] && MODDIR=/data/adb/modules/tricky_store
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"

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

# 1. Kill all running module processes & watchers
if [ -f "$CONFIG_DIR/nobi/state" ]; then
    for _k in refresh cleanup_loop ts_loop teesim_loop; do
        _lpid=$(sed -n "s/^${_k}=//p" "$CONFIG_DIR/nobi/state" 2>/dev/null | head -1 | cut -d' ' -f1)
        case "$_lpid" in ''|*[!0-9]*) ;; *)
            if [ -r "/proc/$_lpid/cmdline" ] && tr '\0' ' ' < "/proc/$_lpid/cmdline" 2>/dev/null | grep -qE 'tricky_store|logcat_cleanup|service\.sh|aswatcher'; then
                kill -9 "$_lpid" 2>/dev/null || true
            fi ;;
        esac
    done
fi
if [ -f "$CONFIG_DIR/nobi/tmp/aswatcher.pid" ]; then
    _wpid=$(cat "$CONFIG_DIR/nobi/tmp/aswatcher.pid" 2>/dev/null | tr -cd '0-9')
    if [ -n "$_wpid" ] && [ -r "/proc/$_wpid/cmdline" ] && tr '\0' ' ' < "/proc/$_wpid/cmdline" 2>/dev/null | grep -q 'aswatcher\.sh'; then
        kill -9 "$_wpid" 2>/dev/null || true
    fi
fi
pkill -9 -f 'aswatcher\.sh' 2>/dev/null || true
for proc in TEESimulator supervisor daemon TrickyStoreOSS; do
    _kill_mod_proc "$proc"
done
pkill -9 -f org.matrix.TEESimulator 2>/dev/null || true
pkill -9 -f io.github.beakthoven.TrickyStoreOSS 2>/dev/null || true

# 2. Release any dangling filesystem mounts
umount -l "$MODDIR" 2>/dev/null || true
umount -l /data/adb/modules/tricky_store 2>/dev/null || true

# 3. Kill GMS + Vending so they reload without our hooks
am force-stop com.android.vending >/dev/null 2>&1
am kill com.google.android.gms >/dev/null 2>&1
killall -9 com.google.android.gms.unstable com.android.vending com.android.vending:background com.android.vending:quick_launch >/dev/null 2>&1

# 4. Remove DenyList entries (Magisk only)
if command -v magisk >/dev/null 2>&1; then
    for p in com.android.vending com.google.android.gms com.google.android.gsf \
             com.google.android.gm com.anu.developers3k.rootchecker \
             gr.nikolasspyr.integritycheck io.github.vvb2060.keyattestation; do
        magisk --denylist rm "$p" >/dev/null 2>&1
    done
fi

# 5. Restore ProjectInfinity-X Settings.Secure spoof config
BK_SECURE="$CONFIG_DIR/nobi/rom_secure_backup"
if [ -d "$BK_SECURE" ] && command -v settings >/dev/null 2>&1; then
    for f in "$BK_SECURE"/*; do
        [ -f "$f" ] || continue
        _k="$(basename "$f")"
        _v="$(cat "$f")"
        if [ "$_v" = "__ABSENT__" ]; then
            settings delete secure "$_k" 2>/dev/null
        else
            settings put secure "$_k" "$_v" 2>/dev/null
        fi
    done
fi

# 6. Revert ROM-level spoof engines
revert_spoof() {
    [ "$(resetprop "$1" 2>/dev/null)" = "$2" ] && resetprop -p --delete "$1" 2>/dev/null
}
revert_spoof persist.sys.pihooks.disable.gms_props                 true
revert_spoof persist.sys.pihooks.disable.gms_key_attestation_block true
revert_spoof persist.sys.entryhooks_enabled                        false
revert_spoof persist.sys.spoof.gms                                 false
revert_spoof persist.sys.pixelprops                                false
revert_spoof persist.sys.pixelprops.gms                            false
revert_spoof persist.sys.pixelprops.gapps                          false
revert_spoof persist.sys.pixelprops.google                         false
revert_spoof persist.sys.pixelprops.pi                             false
revert_spoof persist.sys.pixelprops.qsb                            false
revert_spoof persist.sys.pixelprops.all                            false
revert_spoof persist.sys.pixelprops.gphotos                        false
revert_spoof persist.sys.gameprops.enabled                         false
revert_spoof persist.sys.pixelprops.vending                        false
revert_spoof persist.sys.pp.gms                                    false
revert_spoof persist.sys.pp.finsky                                 false
revert_spoof persist.sys.pihooks.first_api_level                   ""
revert_spoof persist.sys.pihooks.security_patch                    ""
for t in Nobi_Integrity_Fix Nobi_Integrity_Fix-boot Nobi_Integrity_Fix-hourly \
         Nobi_Integrity_Fix-unify Nobi_Integrity_Fix-proc Nobi_Integrity_Fix-keybox; do
    resetprop -p --delete "persist.log.tag.$t" 2>/dev/null || resetprop --delete "persist.log.tag.$t" 2>/dev/null || true
done

# 7. Clean up global PIF prop
rm -f /data/adb/pif.prop

# 8. Clean up orphan PlayIntegrityFix folder if not user's own standalone module
PIF_MOD=/data/adb/modules/playintegrityfix
if [ -d "$PIF_MOD" ]; then
    keep_pif=0
    if [ -f "$PIF_MOD/module.prop" ]; then
        grep -qiE 'Fork|osm0sis|PlayIntegrityFix|inject|chiteroman|KOWX712|MeowDump|ntegrity.?[Bb]ox|webuiIcon' \
            "$PIF_MOD/module.prop" 2>/dev/null && keep_pif=1
    fi
    [ "$keep_pif" = 0 ] && rm -rf "$PIF_MOD" 2>/dev/null
fi

# ==============================================================================
# 9. COMPLETE ZERO-TRACE PURGE (OPTION A)
# ==============================================================================
# Wipe data directory completely (configs, keys, logs, settings, keybox.xml)
case "$CONFIG_DIR" in
    /data/adb/tricky_store|/data/adb/tricky_store/*) rm -rf "$CONFIG_DIR" 2>/dev/null ;;
esac
rm -rf /data/adb/tricky_store 2>/dev/null

# Wipe module directory and staged updates
case "$MODDIR" in
    /data/adb/modules/tricky_store|/data/adb/modules/Nobi_Integrity_Fix|/data/adb/modules_update/tricky_store)
        rm -rf "$MODDIR" 2>/dev/null ;;
esac
rm -rf /data/adb/modules/tricky_store 2>/dev/null
rm -rf /data/adb/modules_update/tricky_store 2>/dev/null

# Wipe temporary markers and logs
rm -f /data/adb/.bootstrapped* 2>/dev/null

exit 0
