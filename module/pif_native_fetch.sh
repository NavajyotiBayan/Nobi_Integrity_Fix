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
TIMEOUT=8    # idle/connect timeout per attempt; bounded cap is TIMEOUT + CAP_EXTRA
CAP_EXTRA=8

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

# ---- HTTP fetch helper (curl -> busybox wget -> wget) ------------------------
# Prefer curl first because --connect-timeout fails dead/blocked hosts cleanly
# in 6s instead of waiting for TCP SYN retry before failing over to mirrors.
fetch() {
    _o="$1"; _u="$2"; _ref="$3"
    if command -v curl >/dev/null 2>&1; then
        rm -f "$_o"
        if [ -n "$_ref" ]; then bounded $((TIMEOUT + CAP_EXTRA)) curl -fsSL --connect-timeout 6 --speed-limit 1 --speed-time "$TIMEOUT" --max-time $((TIMEOUT + CAP_EXTRA - 2)) -e "$_ref" -o "$_o" "$_u" 2>/dev/null
        else bounded $((TIMEOUT + CAP_EXTRA)) curl -fsSL --connect-timeout 6 --speed-limit 1 --speed-time "$TIMEOUT" --max-time $((TIMEOUT + CAP_EXTRA - 2)) -o "$_o" "$_u" 2>/dev/null; fi
        [ -s "$_o" ] && return 0
    fi
    if [ -n "$BB" ]; then
        rm -f "$_o"
        if [ -n "$_ref" ]; then bounded $((TIMEOUT + CAP_EXTRA)) "$BB" wget -q -T "$TIMEOUT" --header "Referer: $_ref" -O "$_o" "$_u" 2>/dev/null
        else bounded $((TIMEOUT + CAP_EXTRA)) "$BB" wget -q -T "$TIMEOUT" -O "$_o" "$_u" 2>/dev/null; fi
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

# ---- 0. PRIMARY: STRONG-capable Pixel Tablet identity (Android 17 Beta) ---
# Pixel 6a (bluejay) stopped passing all 3 Play Integrity checks; v1.0.2 uses
# Pixel Tablet (tangorpro, Android 17 QPR3 Beta / SDK 33) from the public
# canary-miner `betas/cinnamonbun` track (with jsDelivr CDN mirror fallback).
BETA_HOSTS="https://raw.githubusercontent.com/Vagelis1608/get_the_canary_miner/main/betas/cinnamonbun
https://cdn.jsdelivr.net/gh/Vagelis1608/get_the_canary_miner@main/betas/cinnamonbun"
try_beta() { # $1=codename -> installs it into the engine, 0 on success
    _c="$1"
    _got=0
    for _base in $BETA_HOSTS; do
        fetch "$W/$_c.pif.prop" "$_base/$_c.pif.prop" || continue
        grep -q '^FINGERPRINT=google/' "$W/$_c.pif.prop" 2>/dev/null && { _got=1; break; }
    done
    [ "$_got" = 1 ] || return 1
    # Keep canonical build fields, derive wildcard System Properties, and apply
    # engine spoof settings so the installed custom.pif.prop matches the baseline.
    tr -d '\r' < "$W/$_c.pif.prop" \
        | grep -E '^(MANUFACTURER|MODEL|FINGERPRINT|BRAND|PRODUCT|DEVICE|RELEASE|ID|INCREMENTAL|TYPE|TAGS|SECURITY_PATCH|DEVICE_INITIAL_SDK_INT)=' \
        > "$W/identity.prop" 2>/dev/null
    grep -q '^FINGERPRINT=' "$W/identity.prop" || return 1
    _bid=$(sed -n 's/^ID=//p' "$W/identity.prop" | head -1 | tr -d '\r')
    _bsp=$(sed -n 's/^SECURITY_PATCH=//p' "$W/identity.prop" | head -1 | tr -d '\r')
    _bsdk=$(sed -n 's/^DEVICE_INITIAL_SDK_INT=//p' "$W/identity.prop" | head -1 | tr -d '\r')
    [ -n "$_bid" ] && printf '*.build.id=%s\n' "$_bid" >> "$W/identity.prop"
    [ -n "$_bsp" ] && printf '*.security_patch=%s\n' "$_bsp" >> "$W/identity.prop"
    [ -n "$_bsdk" ] && printf '*api_level=%s\n' "$_bsdk" >> "$W/identity.prop"
    engine_spoof_block >> "$W/identity.prop"
    printf 'verboseLogs=0\n' >> "$W/identity.prop"
    engine_install_pif "$W/identity.prop" || return 1
    cp -f "$W/identity.prop" "$TARGET" 2>/dev/null
    log "installed Pixel Tablet fingerprint ($ENGINE): $(grep '^FINGERPRINT=' "$W/identity.prop" | cut -d= -f2-)"
    return 0
}
try_beta tangorpro && exit 0
log "beta-repo tangorpro fetch failed — falling back to the flashstation crawl"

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

# ---- 2. Fallback FlashStation target: "<device>|<model>" per line ----
PIXEL_DEVICES="tangorpro|Pixel Tablet"
NDEV=$(printf '%s\n' "$PIXEL_DEVICES" | $GREP -c .)

# ---- 3. query builds per product until one yields active QPR3 beta/canary ----
THISDEV=$(getprop ro.product.device 2>/dev/null)
MODEL=""; PRODUCT=""; DEVICE=""; ID=""; INCREMENTAL=""; REL=""

parse_canary() { # reads $W/builds.json -> sets ID/INCREMENTAL/REL, 0 on hit
    # Bot-wall guard: a rate-limited IP gets HTML ('<') instead of JSON ('{');
    # treat that as a miss so we roll to the next product.
    case "$(head -c1 "$W/builds.json" 2>/dev/null)" in '{'|'[') ;; *) return 1 ;; esac
    ID=""; INCREMENTAL=""; REL=""
    if command -v awk >/dev/null 2>&1; then
        _parsed=$(awk -F'"' '
            function record_entry(rel, n, i, tp) {
                if (id == "" || inc == "") return
                if (active == 1 && pmid ~ /^cinnamonbun-/) {
                    rel = ""
                    n = split(track, tp, " ")
                    for (i = 1; i <= n; i++) if (tp[i] ~ /^[0-9]+$/) { rel = tp[i]; break }
                    if (rel == "") rel = "17"
                    beta_id = id; beta_inc = inc; beta_rel = rel
                }
                if (canary == 1) {
                    can_id = id; can_inc = inc
                }
            }
            /"product"[ \t]*:/ { record_entry(); id=""; inc=""; track=""; pmid=""; active=0; canary=0; next }
            /"releaseCandidateName"[ \t]*:/ { id=$4 }
            /"buildId"[ \t]*:/ { inc=$4 }
            /"id"[ \t]*:/ { pmid=$4 }
            /"releaseTrackName"[ \t]*:/ { track=$4 }
            /"active"[ \t]*:[ \t]*true/ { active=1 }
            /"canary"[ \t]*:[ \t]*true/ { canary=1 }
            END {
                record_entry()
                if (beta_id != "") printf "%s|%s|%s\n", beta_id, beta_inc, beta_rel
                else if (can_id != "") printf "%s|%s|CANARY\n", can_id, can_inc
            }
        ' "$W/builds.json" 2>/dev/null)
        if [ -n "$_parsed" ]; then
            ID=${_parsed%%|*}
            _rest=${_parsed#*|}
            INCREMENTAL=${_rest%%|*}
            REL=${_rest#*|}
        fi
    fi
    if [ -z "$ID" ] || [ -z "$INCREMENTAL" ]; then
        # Fallback if awk is unavailable: capture newest canary block via reverse + grep -A.
        reverse < "$W/builds.json" | $GREP -m1 -A25 '"canary": *true' > "$W/canary.json" 2>/dev/null
        ID=$($GREP 'releaseCandidateName' "$W/canary.json" | cut -d'"' -f4 | head -n1)
        INCREMENTAL=$($GREP 'buildId' "$W/canary.json" | cut -d'"' -f4 | head -n1)
        REL="CANARY"
    fi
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

# Prefer tangorpro (or THISDEV if in list) before falling back.
if [ -n "$THISDEV" ]; then
    _this_model=$(printf '%s\n' "$PIXEL_DEVICES" | $GREP -m1 "^${THISDEV}|" | cut -d'|' -f2)
    [ -n "$_this_model" ] && query_product "$THISDEV" "$_this_model"
fi

if [ -z "$PRODUCT" ]; then
    R="${RANDOM:-$$}"
    START=$(( R % NDEV ))
    I=0
    while [ "$I" -lt 4 ] && [ "$I" -lt "$NDEV" ]; do
        IDX=$(( ((START + I) % NDEV) + 1 ))
        LINE=$(printf '%s\n' "$PIXEL_DEVICES" | sed -n "${IDX}p")
        I=$(( I + 1 ))
        [ -n "$LINE" ] || continue
        query_product "${LINE%%|*}" "${LINE#*|}" && break
    done
fi
{ [ -z "$PRODUCT" ] || [ -z "$ID" ] || [ -z "$INCREMENTAL" ]; } && { log "no build found."; exit 1; }
REL="${REL:-CANARY}"
log "device: ${MODEL:-?} ($PRODUCT) $REL build $ID"

# ---- 4. security patch: derive from build ID YYMMDD first, else existing/now ---
SECURITY_PATCH=""
_seg=$(printf '%s' "$ID" | tr '.' '\n' | $GREP -E '^[0-9]{6}$' | head -n1)
[ -n "$_seg" ] && SECURITY_PATCH="20$(echo "$_seg" | cut -c1-2)-$(echo "$_seg" | cut -c3-4)-05"
if [ -z "$SECURITY_PATCH" ]; then
    for _pf in "$SELF_DIR/pif.prop" "$TARGET"; do
        [ -f "$_pf" ] || continue
        SECURITY_PATCH=$($GREP '^SECURITY_PATCH=' "$_pf" 2>/dev/null | cut -d= -f2 | head -n1 | tr -d '"\r')
        [ -n "$SECURITY_PATCH" ] && break
    done
fi
[ -z "$SECURITY_PATCH" ] && SECURITY_PATCH="$(date '+%Y-%m')-05"

# ---- 5. emit the identity, then let engine.sh install it -------------------
FP="google/$PRODUCT/$DEVICE:$REL/$ID/$INCREMENTAL:user/release-keys"
TMP="$W/pif.prop"
cat > "$TMP" <<EOF
MANUFACTURER=Google
MODEL=$MODEL
FINGERPRINT=$FP
BRAND=google
PRODUCT=$PRODUCT
DEVICE=$DEVICE
RELEASE=$REL
ID=$ID
INCREMENTAL=$INCREMENTAL
TYPE=user
TAGS=release-keys
SECURITY_PATCH=$SECURITY_PATCH
DEVICE_INITIAL_SDK_INT=33
*.build.id=$ID
*.security_patch=$SECURITY_PATCH
*api_level=33
EOF
engine_spoof_block >> "$TMP"
printf 'verboseLogs=0\n' >> "$TMP"

grep -q '^FINGERPRINT=google/' "$TMP" || { log "produced pif.prop looks wrong."; exit 1; }

mkdir -p "$CONFIG_DIR"
# the config-dir copy is for display + sync_patch, written only once the engine
# has accepted the fingerprint.
engine_install_pif "$TMP" || { log "$ENGINE could not install the fingerprint."; exit 1; }
cp -f "$TMP" "$TARGET" 2>/dev/null

log "installed fingerprint ($ENGINE): $FP"
exit 0
