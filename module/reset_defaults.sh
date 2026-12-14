#!/system/bin/sh
# Nobi_Integrity_Fix — reset the WebUI-tunable settings to a fresh-install state.
#
# Called from the WebUI (Advanced → Reset to defaults) and usable from a root
# shell:  sh /data/adb/modules/tricky_store/reset_defaults.sh
#
# Every setting the WebUI can change defaults to "file absent", so a reset is
# purely deletions; then the Action re-runs in the background, which is the
# same path a fresh install takes (target list, fingerprint fetch with all its
# fallbacks, STRONG spoof flags, security patch, Play Integrity restart). The
# fetched fingerprint overwrites an imported one, so nothing needs deleting for
# that either — and deleting it would leave no fingerprint if the network is
# down.
#
# Deliberately kept:
#   keybox.xml, the custom-keybox switch + the imported per-app keyboxes and
#     their map (nobi/apps.map)
#     (user data, and the auto-fetch would overwrite a user's own keybox)
#   hbk, security_patch.txt, pif files, target.txt (derived state; Action
#     regenerates what needs regenerating)
#   the WebUI language (a browser preference, not a module setting)

case "$0" in
    */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   MODPATH="$PWD" ;;
esac
[ -f "$MODPATH/module.prop" ] || MODPATH=/data/adb/modules/tricky_store

# Every setting lives in one key=value file, so a reset is one rewrite: the file
# is written out again with every setting at its default. The Advanced tab's
# spoof-flag overrides and the user-added target packages go with it.
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh"
: "${AS_LOGS:=/data/adb/tricky_store/nobi/logs}"
mkdir -p "$AS_LOGS" 2>/dev/null
rm -f "$AS_CONF" "$AS_SPOOF" "$AS_PKGS" "$CONFIG_DIR/custom.pif.prop" 2>/dev/null
as_seed
# Reset active fingerprint back to shipped Pixel Tablet baseline before Action
# attempts an online refresh, so an offline reset never retains a stale PIF.
if [ -f "$MODPATH/engine.sh" ] && [ -s "$MODPATH/pif_fallback_1.prop" ]; then
    . "$MODPATH/engine.sh"
    cp -f "$MODPATH/pif_fallback_1.prop" "$CONFIG_DIR/pif.prop" 2>/dev/null
    engine_install_pif "$MODPATH/pif_fallback_1.prop" >/dev/null 2>&1 || :
    engine_sync_pif_state "$MODPATH/pif_fallback_1.prop" >/dev/null 2>&1 || :
fi
# custom_pif is back at its default (off), so the Action below fetches a fresh
# fingerprint over the baseline, clearing stale keybox cache markers too.
command -v st_del >/dev/null 2>&1 && {
    st_del kb_etag
    st_del kb_last_mod
    st_del kb_url_hash
    st_del kb_remote_sha
}
# the interval is back at its default too, so tell the refresh loop - it is
# otherwise still waiting out whatever was set before the reset
as_notify

# The status prefix is default-on again; the next status fetch writes it back.
# Re-run the Action in the background, exactly like the first boot does: under
# busybox ash when available (action.sh's `set +o standalone` needs it), with
# AS_FAST=1 so the cosmetic progress sleeps are skipped.
BB=""
for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox; do
    [ -x "$bb" ] && BB="$bb" && break
done
if [ -x "$MODPATH/action.sh" ] || [ -f "$MODPATH/action.sh" ]; then
    if [ -n "$BB" ]; then
        AS_FAST=1 "$BB" sh "$MODPATH/action.sh" >"$AS_LOGS/action-reset.log" 2>&1 &
    else
        AS_FAST=1 sh "$MODPATH/action.sh" >"$AS_LOGS/action-reset.log" 2>&1 &
    fi
fi

echo "OK"
exit 0
