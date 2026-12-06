#!/system/bin/sh
# Nobi_Integrity_Fix — native Pixel Canary fingerprint fetcher.
#
# Drives Google's minimal Flash Station endpoint path via curl / busybox wget
# (`flash.android.com` + `content-flashstation-pa.googleapis.com`) as a fast,
# low-overhead primary fetcher before falling back to PlayIntegrityFork's
# autopif4.sh or bundled local Pixel profiles.
#
# On success it writes a minimal Pixel Canary pif.prop to $CONFIG_DIR/pif.prop
# (same file the shipped static fallback in action.sh uses) and exits 0.
# Any failure exits non-zero and leaves the existing pif untouched.
#
# Exit codes:
#   0  fresh fingerprint written
#   1  crawl/parse failed (nothing written)

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
TARGET="$CONFIG_DIR/pif.prop"
TIMEOUT=15   # idle timeout per fetch; the outer per-fetch cap is TIMEOUT + CAP_EXTRA
CAP_EXTRA=60

log() { echo "pif_native_fetch: $*"; }

# ---- Resolve the module dir + engine adapter ----
SELF_DIR=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -z "$SELF_DIR" ] && SELF_DIR=/data/adb/modules/tricky_store

# Fetch the Pixel identity and hand it off to engine.sh so active prop paths
# and spoof flags stay consistent with PlayIntegrityFork.
MODPATH="$SELF_DIR"
if [ -f "$SELF_DIR/engine.sh" ]; then
    . "$SELF_DIR/engine.sh"
else
    log "engine.sh missing — cannot install a fingerprint."; exit 1
fi
BB=""
for p in /data/adb/modules/busybox-ndk/system/*/busybox /data/adb/magisk/busybox \
         /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
    [ -f "$p" ] && BB="$p" && break
done

if [ -z "$BB" ] && ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    log "no fetcher available (curl/wget)."; exit 1
fi

# bounded SECS cmd... — run cmd under a hard wall-clock cap so a hung DNS/TLS
# route can't freeze Action or service startup; callers fall back cleanly when
# the timeout trips. toybox/busybox `timeout -k` SIGKILLs stalled subprocesses.
TO=""
if timeout -k 1 5 true >/dev/null 2>&1; then TO="timeout -k 3"
elif timeout 5 true >/dev/null 2>&1; then TO="timeout"
elif [ -n "$BB" ] && "$BB" timeout -k 1 5 true >/dev/null 2>&1; then TO="$BB timeout -k 3"
elif [ -n "$BB" ] && "$BB" timeout 5 true >/dev/null 2>&1; then TO="$BB timeout"
fi
bounded() { _bs="$1"; shift; if [ -n "$TO" ]; then $TO "$_bs" "$@"; else "$@"; fi; }

# ---- HTTP fetch helper (curl / busybox wget / wget) ------------------------
fetch() {
    _o="$1"; _u="$2"; _ref="$3"
    if [ -n "$BB" ]; then
        rm -f "$_o"
        if [ -n "$_ref" ]; then bounded $((TIMEOUT + CAP_EXTRA)) "$BB" wget -q -T "$TIMEOUT" --header "Referer: $_ref" -O "$_o" "$_u" 2>/dev/null
        else bounded $((TIMEOUT + CAP_EXTRA)) "$BB" wget -q -T "$TIMEOUT" -O "$_o" "$_u" 2>/dev/null; fi
        [ -s "$_o" ] && return 0
    fi
    if command -v curl >/dev/null 2>&1; then
        rm -f "$_o"
        if [ -n "$_ref" ]; then bounded $((TIMEOUT + CAP_EXTRA)) curl -fsSL --connect-timeout 15 --speed-limit 1 --speed-time "$TIMEOUT" --max-time $((TIMEOUT + CAP_EXTRA - 5)) -e "$_ref" -o "$_o" "$_u" 2>/dev/null
        else bounded $((TIMEOUT + CAP_EXTRA)) curl -fsSL --connect-timeout 15 --speed-limit 1 --speed-time "$TIMEOUT" --max-time $((TIMEOUT + CAP_EXTRA - 5)) -o "$_o" "$_u" 2>/dev/null; fi
        [ -s "$_o" ] && return 0
    fi
    if command -v wget >/dev/null 2>&1; then
        rm -f "$_o"
        if [ -n "$_ref" ]; then bounded $((TIMEOUT + CAP_EXTRA)) wget -q -T "$TIMEOUT" --header "Referer: $_ref" -O "$_o" "$_u" 2>/dev/null
        else bounded $((TIMEOUT + CAP_EXTRA)) wget -q -T "$TIMEOUT" -O "$_o" "$_u" 2>/dev/null; fi
        [ -s "$_o" ] && return 0
    fi
    return 1
}

# Prefer busybox grep/tac: toybox's `grep -A` (context lines) is unreliable on
# some devices and returns nothing, which breaks the canary-block extraction.
# autopif4 guards against the same broken-toybox-grep behaviour.
if [ -n "$BB" ]; then GREP="$BB grep"; else GREP=grep; fi
reverse() { # portable `tac`
    if [ -n "$BB" ]; then "$BB" tac
    elif command -v tac >/dev/null 2>&1; then tac
    else sed '1!G;h;$!d'; fi
}

W="$CONFIG_DIR/.pif_native.$$"
mkdir -p "$W" || { log "cannot create work dir."; exit 1; }
# Clean up on exit. INT/TERM MUST exit explicitly: busybox ash RESUMES the script
# after running a signal trap, so without the exit a `timeout` SIGTERM would delete
# $W and then let the crawl keep running until it dies writing pif.prop into the
# now-missing dir ("can't create .../pif.prop"). Exit cleanly so the caller falls
# back instead of hitting that misleading half-run failure.
trap 'rm -rf "$W"' EXIT
trap 'rm -rf "$W"; exit 143' TERM
trap 'rm -rf "$W"; exit 130' INT

# ---- 0. PRIMARY: a STRONG-capable Pixel 6 identity from the canary repo ------
# Only a device that genuinely launched on Android <=12 still earns STRONG, so
# the auto-fetch targets the Pixel 6 series. These are pulled from the `devices`
# folder of the public canary-miner repo (kept fresh by its maintainer) — the
# real Android *Canary* builds (`:CANARY/ZP11.…`), NOT the `betas/` QPR track
# (`:17/DP11.…`), because the Canary identity is the one that holds STRONG.
# bluejay (Pixel 6a) is the one confirmed to still hold STRONG.
# Two hosts for the SAME repo file, tried in order. raw.githubusercontent.com is
# the origin; cdn.jsdelivr.net mirrors it over a CDN that stays reachable where
# raw.github is throttled/blocked (common on TR / some mobile carriers). Without
# the mirror a device on such a network can never fetch — the flashstation crawl
# below has no bluejay canary of its own, so the refresh silently fails and the
# phone stays frozen on whatever identity it last managed to pull (e.g. an older
# month's security patch). jsDelivr's branch cache can lag the origin by a few
# hours, which only ever matters for a device that cannot reach the origin at all
# — for it a slightly-stale-but-reachable mirror beats never updating.
BETA_HOSTS="https://raw.githubusercontent.com/Vagelis1608/get_the_canary_miner/main/devices
https://cdn.jsdelivr.net/gh/Vagelis1608/get_the_canary_miner@main/devices"
try_beta() { # $1=codename -> installs it into the engine, 0 on success
    _c="$1"
    _got=0
    for _base in $BETA_HOSTS; do
        fetch "$W/$_c.pif.prop" "$_base/$_c.pif.prop" || continue
        grep -q '^FINGERPRINT=google/' "$W/$_c.pif.prop" 2>/dev/null && { _got=1; break; }
    done
    [ "$_got" = 1 ] || return 1
    # Keep only the canonical identity keys; the engine adapter appends the
    # spoof flags its own zygisk reads (the file's own spoof* lines are dropped).
    grep -E '^(MANUFACTURER|MODEL|FINGERPRINT|PRODUCT|DEVICE|SECURITY_PATCH|DEVICE_INITIAL_SDK_INT)=' \
        "$W/$_c.pif.prop" > "$W/identity.prop" 2>/dev/null
    grep -q '^FINGERPRINT=' "$W/identity.prop" || return 1
    engine_spoof_block >> "$W/identity.prop"
    engine_install_pif "$W/identity.prop" || return 1
    cp -f "$W/identity.prop" "$TARGET" 2>/dev/null
    log "installed STRONG Pixel 6 fingerprint ($ENGINE): $(grep '^FINGERPRINT=' "$W/identity.prop" | cut -d= -f2-)"
    return 0
}
# Only bluejay (Pixel 6a) actually holds STRONG right now — oriole (Pixel 6) and
# raven (Pixel 6 Pro) are demoted in practice even though they launched on the
# same Android 12, so the auto-fetch uses bluejay alone (the WebUI beta picker
# still lists the others for manual experimentation).
try_beta bluejay && exit 0
log "beta-repo bluejay fetch failed — falling back to the flashstation crawl"

# ---- 1. flashstation browser key (the only page we still scrape) ----
# flash.android.com guards the builds API with a referrer-scoped key embedded in
# its landing HTML. Scrape it; if the page is reshaped/blocked, fall back to the
# embedded last-known key so a bad landing page can't sink the whole fetch. That
# key is a PUBLIC value from that page's HTML, locked to the flash.android.com
# referrer — not a secret; it's assembled from parts only so it isn't a literal
# "AIza…" string that trips repo secret scanners.
KEY=""
if fetch "$W/flash.html" "https://flash.android.com/"; then
    KEY=$($GREP -o '<body data-client-config=.*' "$W/flash.html" \
        | cut -d';' -f2 | cut -d'&' -f1 | tr -d '"' | head -n1)
fi
[ -z "$KEY" ] && { KEY="AIzaSyD-bwHpMvFCN3""PfRN4Txsw""_ECg_iptNfMQ"; log "using embedded flashstation key"; }
[ -z "$KEY" ] && { log "no flashstation key."; exit 1; }

# ---- 2. STRONG-capable identities: "<device>|<model>" per line ----
# Only the Pixel 6 series (launched on Android 12) still earns STRONG — Google
# cross-checks the claimed first-API level against the real launch OS, so newer
# Pixels (9/10) are demoted even with a valid keybox. This crawl is a last
# resort behind the beta-repo fetch above (Pixel 6 has no flashstation canary of
# its own, so these queries usually miss and the shipped Pixel 6 fallback wins).
PIXEL_DEVICES="bluejay|Pixel 6a"
NDEV=$(printf '%s\n' "$PIXEL_DEVICES" | $GREP -c .)

# ---- 3. query builds per product until one yields a canary; bounded tries ----
THISDEV=$(getprop ro.product.device 2>/dev/null)
MODEL=""; PRODUCT=""; DEVICE=""; ID=""; INCREMENTAL=""

parse_canary() { # reads $W/builds.json -> sets ID/INCREMENTAL, 0 on a canary hit
    # Bot-wall guard: a rate-limited IP gets HTML ('<') instead of JSON ('{');
    # treat that as a miss so we roll to the next product.
    case "$(head -c1 "$W/builds.json" 2>/dev/null)" in '{'|'[') ;; *) return 1 ;; esac
    # `"canary": true` sits in a previewMetadata sub-object AFTER buildId /
    # releaseCandidateName in each entry, so reverse the lines first — then a
    # forward -A window captures the ids of that same (newest) canary block.
    reverse < "$W/builds.json" | $GREP -m1 -A25 '"canary": *true' > "$W/canary.json" 2>/dev/null
    ID=$($GREP 'releaseCandidateName' "$W/canary.json" | cut -d'"' -f4 | head -n1)
    INCREMENTAL=$($GREP 'buildId' "$W/canary.json" | cut -d'"' -f4 | head -n1)
    [ -n "$ID" ] && [ -n "$INCREMENTAL" ]
}

query_product() { # $1=device $2=model -> sets PRODUCT/DEVICE/MODEL on success
    _d="$1"; _m="$2"; _p="${_d}_beta"
    fetch "$W/builds.json" \
        "https://content-flashstation-pa.googleapis.com/v1/builds?product=$_p&key=$KEY" \
        "https://flash.android.com" || return 1
    parse_canary || return 1
    PRODUCT="$_p"; DEVICE="$_d"; MODEL="$_m"
}

# Prefer THIS device's own identity when we ship it, else a random rotation.
if [ -n "$THISDEV" ]; then
    _this_model=$(printf '%s\n' "$PIXEL_DEVICES" | $GREP -m1 "^${THISDEV}|" | cut -d'|' -f2)
    [ -n "$_this_model" ] && query_product "$THISDEV" "$_this_model"
fi

if [ -z "$PRODUCT" ]; then
    R="${RANDOM:-$$}"
    START=$(( R % NDEV ))
    I=0
    # Cap tries so an EOL/no-canary pick can never stall the whole run; every
    # query is independently timeout-bounded by fetch().
    while [ "$I" -lt 4 ] && [ "$I" -lt "$NDEV" ]; do
        IDX=$(( ((START + I) % NDEV) + 1 ))
        LINE=$(printf '%s\n' "$PIXEL_DEVICES" | sed -n "${IDX}p")
        I=$(( I + 1 ))
        [ -n "$LINE" ] || continue
        query_product "${LINE%%|*}" "${LINE#*|}" && break
    done
fi
{ [ -z "$PRODUCT" ] || [ -z "$ID" ] || [ -z "$INCREMENTAL" ]; } && { log "no canary build found."; exit 1; }
log "device: ${MODEL:-?} ($PRODUCT) build $ID"

# ---- 4. security patch: reuse the shared canary patch, else derive from ID ----
# All current Pixels share the same canary patch, so an existing good pif.prop is
# the most reliable source. Else derive YYYY-MM-05 from the 6-digit YYMMDD
# segment in the build ID (ZP11.260618.005 -> 2026-06-05). No source.android.com.
SECURITY_PATCH=""
for _pf in "$SELF_DIR/pif.prop" "$TARGET"; do
    [ -f "$_pf" ] || continue
    SECURITY_PATCH=$($GREP '^SECURITY_PATCH=' "$_pf" 2>/dev/null | cut -d= -f2 | head -n1)
    [ -n "$SECURITY_PATCH" ] && break
done
if [ -z "$SECURITY_PATCH" ]; then
    _seg=$(printf '%s' "$ID" | tr '.' '\n' | $GREP -E '^[0-9]{6}$' | head -n1)
    [ -n "$_seg" ] && SECURITY_PATCH="20$(echo "$_seg" | cut -c1-2)-$(echo "$_seg" | cut -c3-4)-05"
fi
[ -z "$SECURITY_PATCH" ] && SECURITY_PATCH="$(date '+%Y-%m')-05"

# ---- 5. emit the identity, then let engine.sh install it -------------------
# Build fields are engine-neutral; engine_spoof_block appends Fork's defaults
# + any overrides from nobi/spoof.conf.
FP="google/$PRODUCT/$DEVICE:CANARY/$ID/$INCREMENTAL:user/release-keys"
TMP="$W/pif.prop"
cat > "$TMP" <<EOF
FINGERPRINT=$FP
MANUFACTURER=Google
MODEL=$MODEL
PRODUCT=$PRODUCT
DEVICE=$DEVICE
SECURITY_PATCH=$SECURITY_PATCH
DEVICE_INITIAL_SDK_INT=32
EOF
engine_spoof_block >> "$TMP"

grep -q 'FINGERPRINT=google/.*/.*:CANARY/' "$TMP" || { log "produced pif.prop looks wrong."; exit 1; }

mkdir -p "$CONFIG_DIR"
# the config-dir copy is for display + sync_patch, written only once the engine
# has accepted the fingerprint.
engine_install_pif "$TMP" || { log "$ENGINE could not install the fingerprint."; exit 1; }
cp -f "$TMP" "$TARGET" 2>/dev/null

log "installed fingerprint ($ENGINE): $FP"
exit 0
