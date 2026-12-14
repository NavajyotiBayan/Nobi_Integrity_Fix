#!/system/bin/sh
# Nobi_Integrity_Fix — beta_pif.sh
# Browse and fetch the public Pixel beta fingerprints (the canary-miner repo),
# and hand a chosen one to import_pif.sh. All networking stays in shell
# (busybox wget -> curl -> wget), like keybox_fetch / status_fetch.
# The WebUI calls:
#   sh beta_pif.sh list        -> one device codename per line (e.g. "oriole")
#   sh beta_pif.sh get <code>  -> download <code>.pif.prop and import it; prints
#                                 import_pif.sh's "OK" or "ERR: <reason>".
#
# The chosen beta is a complete custom.pif.prop, so import_pif.sh records it as a
# custom pif (name + brand/model shown in the WebUI / Action, auto-fetch off).

case "$0" in
    */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   MODPATH="$PWD" ;;
esac
[ -z "$MODPATH" ] && MODPATH="$PWD"
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh"

# Point to the public `betas/cinnamonbun` track (Android 17 QPR3 Beta, incl.
# Pixel Tablet `tangorpro` `DP11...` STRONG-passing baseline).
API="https://api.github.com/repos/Vagelis1608/get_the_canary_miner/contents/betas/cinnamonbun"
RAW="https://raw.githubusercontent.com/Vagelis1608/get_the_canary_miner/main/betas/cinnamonbun"
# CDN mirror of the same repo. raw.githubusercontent.com is throttled/blocked on
# some carriers (notably TR), where the download would fail even though api.github
# (the `list` host) still answers — so the picker shows devices but fetching one
# dies. jsDelivr stays reachable there; the `get` path falls back to it.
CDN="https://cdn.jsdelivr.net/gh/Vagelis1608/get_the_canary_miner@main/betas/cinnamonbun"

BB=""
for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox; do
    [ -x "$bb" ] && BB="$bb" && break
done

# Hard wall-clock cap so a stuck download can't hang the WebUI's root call.
TO=""
if timeout -k 1 5 true >/dev/null 2>&1; then TO="timeout -k 3"
elif timeout 5 true >/dev/null 2>&1; then TO="timeout"
elif [ -n "$BB" ] && "$BB" timeout -k 1 5 true >/dev/null 2>&1; then TO="$BB timeout -k 3"
elif [ -n "$BB" ] && "$BB" timeout 5 true >/dev/null 2>&1; then TO="$BB timeout"
fi
bounded() { _b="$1"; shift; if [ -n "$TO" ]; then $TO "$_b" "$@"; else "$@"; fi; }

dl_out() {
    if [ -n "$BB" ]; then bounded 60 $BB wget -q -T 20 -O - "$1" 2>/dev/null && return 0; fi
    if command -v curl >/dev/null 2>&1; then bounded 60 curl -fsSL --connect-timeout 15 --max-time 55 "$1" 2>/dev/null && return 0; fi
    if command -v wget >/dev/null 2>&1; then bounded 60 wget -q -T 20 -O - "$1" 2>/dev/null && return 0; fi
    return 1
}
dl_to() {
    _o="$1"; _u="$2"; rm -f "$_o"
    if [ -n "$BB" ]; then bounded 90 $BB wget -q -T 30 -O "$_o" "$_u" 2>/dev/null; [ -s "$_o" ] && return 0; fi
    if command -v curl >/dev/null 2>&1; then bounded 90 curl -fsSL --connect-timeout 15 --max-time 85 -o "$_o" "$_u" 2>/dev/null; [ -s "$_o" ] && return 0; fi
    if command -v wget >/dev/null 2>&1; then bounded 90 wget -q -T 30 -O "$_o" "$_u" 2>/dev/null; [ -s "$_o" ] && return 0; fi
    return 1
}

case "${1:-}" in
    list)
        # GitHub contents API -> one codename per line.
        _out=$(dl_out "$API" 2>/dev/null | tr ',' '\n' \
            | sed -n 's/.*"name"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9_]*\)\.pif\.prop".*/\1/p')
        if [ -n "$_out" ]; then
            printf '%s\n' "$_out"
        else
            for _d in tangorpro bluejay oriole raven panther cheetah lynx shiba husky akita tokay caiman komodo comet tegu frankel blazer mustang rango stallion cubs grizzly kodiak yogi felix; do
                echo "$_d"
            done
        fi
        ;;
    get)
        _code=$(printf '%s' "$2" | tr -cd 'A-Za-z0-9_')
        [ -n "$_code" ] || { echo "ERR: bad name"; exit 1; }
        if command -v as_tmp >/dev/null 2>&1; then
            _tmp=$(as_tmp "$_code.pif.prop")
        else
            _tmp="/data/local/tmp/$_code.pif.prop"
        fi
        if ! dl_to "$_tmp" "$RAW/$_code.pif.prop" && ! dl_to "$_tmp" "$CDN/$_code.pif.prop"; then
            echo "ERR: download failed"; rm -f "$_tmp"; exit 1
        fi
        if ! grep -q '^FINGERPRINT=' "$_tmp" 2>/dev/null; then
            echo "ERR: not a fingerprint file"; rm -f "$_tmp"; exit 1
        fi
        grep -E '^(MANUFACTURER|MODEL|FINGERPRINT|BRAND|PRODUCT|DEVICE|RELEASE|ID|INCREMENTAL|TYPE|TAGS|SECURITY_PATCH|DEVICE_INITIAL_SDK_INT)=' "$_tmp" > "${_tmp}.clean" 2>/dev/null
        [ -s "${_tmp}.clean" ] && mv -f "${_tmp}.clean" "$_tmp" || rm -f "${_tmp}.clean"
        # engine_install_pif expands clean Build Fields into wildcard System
        # Properties (*.build.id / *.security_patch / *api_level) + STRONG flags.
        sh "$MODPATH/import_pif.sh" "$_tmp"
        _rc=$?
        rm -f "$_tmp"
        exit $_rc
        ;;
    *)
        echo "usage: beta_pif.sh list | get <codename>"; exit 1
        ;;
esac
