#!/system/bin/sh
# Nobi_Integrity_Fix — Private Keybox Auto-Fetch
#
# Supports:
# 1. Private/Public GitHub repository via GitHub REST API (with or without PAT token)
# 2. Direct raw URL (GitHub raw, GitLab raw, Cloudflare Worker, or custom endpoint)
# 3. Base64 or plaintext XML payloads
#
#   sh keybox_fetch.sh [--force]
#
# Exit codes:
#   0  keybox updated (new content written)
#   2  no change (HTTP 304 Not Modified or identical XML hash)
#   1  fetch / verify / CRL guard failed (existing keybox preserved)

FORCE_FETCH=0
for _arg in "$@"; do
    case "$_arg" in
        --force|-f) FORCE_FETCH=1 ;;
    esac
done

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
TARGET="$CONFIG_DIR/keybox.xml"
MODPATH="${MODPATH:-/data/adb/modules/tricky_store}"

log() { echo "nobi_keybox_fetch: $*"; }

if [ -f "$MODPATH/as_store.sh" ]; then
    . "$MODPATH/as_store.sh"
else
    log "as_store.sh missing - refusing to touch keybox."
    exit 1
fi

# Custom-keybox mode: user manages keybox.xml locally
if as_on custom_keybox; then
    log "custom keybox active — skipping remote fetch."
    exit 2
fi

# ---- Resolve helpers & downloaders ----
SELF_DIR=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -z "$SELF_DIR" ] && SELF_DIR=/data/adb/modules/tricky_store
BB=""
for bb in /data/adb/ksu/bin/busybox /data/adb/magisk/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox "$(command -v busybox 2>/dev/null)"; do
    [ -n "$bb" ] && [ -x "$bb" ] && BB="$bb" && break
done

B64DEC=""
if echo dGVzdA== | base64 -d >/dev/null 2>&1; then
    B64DEC="base64 -d"
else
    for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
        if [ -x "$bb" ] && echo dGVzdA== | "$bb" base64 -d >/dev/null 2>&1; then
            B64DEC="$bb base64 -d"; break
        fi
    done
fi

# Protected Default Cloud Shield Endpoint
_DEF_B64="aHR0cHM6Ly9ub2JpLWtleWJveC1ib3QuYmF5YW5uYXZhanlvdGkud29ya2Vycy5kZXYvYXBpL2tleWJveD9zZWNyZXQ9Tm9iaV9JbnRlZ3JpdHlfRml4"
DEFAULT_SHIELD_URL=""
if [ -n "$B64DEC" ]; then
    DEFAULT_SHIELD_URL=$(echo "$_DEF_B64" | $B64DEC 2>/dev/null)
elif command -v base64 >/dev/null 2>&1 && echo "$_DEF_B64" | base64 -d >/dev/null 2>&1; then
    DEFAULT_SHIELD_URL=$(echo "$_DEF_B64" | base64 -d 2>/dev/null)
fi

GITHUB_REPO=$(as_get github_repo 2>/dev/null | sed -E 's#^https?://github\.com/##; s#/+$##; s#\.git$##; s#/+$##')
GITHUB_TOKEN=$(as_get github_token 2>/dev/null)
GITHUB_BRANCH=$(as_get github_branch "main" 2>/dev/null)
GITHUB_PATH=$(as_get github_path "keybox.xml" 2>/dev/null | sed 's#^/*##')
CUSTOM_URL=$(as_get keybox_url 2>/dev/null | sed -E 's#^https?://github\.com/([^/]+/[^/]+)/blob/([^/]+)/(.*)$#https://raw.githubusercontent.com/\1/\2/\3#')
[ -z "$CUSTOM_URL" ] && [ -n "$KEYBOX_BASE_URL" ] && CUSTOM_URL="$KEYBOX_BASE_URL"
KEYBOX_API_KEY=$(as_get keybox_api_key 2>/dev/null)

AUTH_HDR=""
ACCEPT_HDR=""
API_KEY_HDR=""
SRC_DESC=""
RAW_FALLBACK_URL=""

if [ -n "$CUSTOM_URL" ]; then
    case "$CUSTOM_URL" in
        https://*) ;;
        *) log "refusing non-HTTPS custom keybox URL."; exit 1 ;;
    esac
    FETCH_URL="$CUSTOM_URL"
    [ -n "$KEYBOX_API_KEY" ] && API_KEY_HDR="X-API-Key: ${KEYBOX_API_KEY}"
    SRC_DESC="Custom Remote URL"
elif [ -n "$GITHUB_REPO" ]; then
    FETCH_URL="https://api.github.com/repos/${GITHUB_REPO}/contents/${GITHUB_PATH}?ref=${GITHUB_BRANCH}"
    [ -n "$GITHUB_TOKEN" ] && AUTH_HDR="Authorization: token ${GITHUB_TOKEN}"
    [ -z "$GITHUB_TOKEN" ] && RAW_FALLBACK_URL="https://raw.githubusercontent.com/${GITHUB_REPO}/${GITHUB_BRANCH}/${GITHUB_PATH}"
    ACCEPT_HDR="Accept: application/vnd.github.v3.raw"
    SRC_DESC="GitHub ($GITHUB_REPO @ $GITHUB_BRANCH:$GITHUB_PATH)"
elif [ -n "$DEFAULT_SHIELD_URL" ]; then
    FETCH_URL="$DEFAULT_SHIELD_URL"
    SRC_DESC="Nobi Cloud Shield (Default)"
else
    log "No remote source configured. Configure in WebUI or use local keybox."
    exit 1
fi

SHA256=""
if command -v sha256sum >/dev/null 2>&1; then
    SHA256="sha256sum"
else
    for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
        if [ -x "$bb" ] && echo x | "$bb" sha256sum >/dev/null 2>&1; then
            SHA256="$bb sha256sum"; break
        fi
    done
fi
[ -z "$SHA256" ] && { log "no sha256sum available."; exit 1; }

TO=""
if timeout -k 1 5 true >/dev/null 2>&1; then TO="timeout -k 3"
elif timeout 5 true >/dev/null 2>&1; then TO="timeout"
elif [ -n "$BB" ] && "$BB" timeout -k 1 5 true >/dev/null 2>&1; then TO="$BB timeout -k 3"
elif [ -n "$BB" ] && "$BB" timeout 5 true >/dev/null 2>&1; then TO="$BB timeout"
fi
bounded() { _bs="$1"; shift; if [ -n "$TO" ]; then $TO "$_bs" "$@"; else "$@"; fi; }

mkdir -p "$CONFIG_DIR"
TMP=$(as_tmp "keybox.$$")
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT
trap 'rm -rf "$TMP"; exit 130' INT
trap 'rm -rf "$TMP"; exit 143' TERM

DISK_HASH=""
[ -s "$TARGET" ] && DISK_HASH=$($SHA256 < "$TARGET" | awk '{print tolower($1)}')
# Include credentials in URL_HASH so changing API key / PAT invalidates cached ETag.
URL_HASH=$(printf '%s\n%s\n%s' "$FETCH_URL" "$KEYBOX_API_KEY" "$GITHUB_TOKEN" | $SHA256 | awk '{print tolower($1)}')
STORED_URL_HASH=$(st_get kb_url_hash 2>/dev/null)
STORED_SHA=$(st_get kb_remote_sha 2>/dev/null)
STORED_ETAG=$(st_get kb_etag 2>/dev/null)
STORED_LMOD=$(st_get kb_last_mod 2>/dev/null)

USE_COND=0
if [ "$FORCE_FETCH" = "0" ] && [ -s "$TARGET" ] && [ "$(st_get keybox_revoked 2>/dev/null)" != "1" ] \
   && [ -n "$DISK_HASH" ] && [ "$DISK_HASH" = "$STORED_SHA" ] \
   && [ -n "$URL_HASH" ] && [ "$URL_HASH" = "$STORED_URL_HASH" ] \
   && [ -n "${STORED_ETAG}${STORED_LMOD}" ]; then
    USE_COND=1
fi

FETCH_NOT_MODIFIED=0
RESP_ETAG=""
RESP_LMOD=""

run_engine() {
    _eng="$1"; _out="$2"; _u="$3"; _hdr="$TMP/hdr"
    rm -f "$_out" "$_hdr"
    FETCH_NOT_MODIFIED=0

    case "$_eng" in
        curl)
            if command -v curl >/dev/null 2>&1; then
                # Pass sensitive headers via -K - stdin so tokens stay out of /proc/pid/cmdline,
                # enforce HTTPS, and disable -L redirects when sending X-API-Key to avoid
                # cross-origin header leakage.
                _nl='
'
                _cfg_k=""
                [ -n "$AUTH_HDR" ] && _cfg_k="${_cfg_k}header = \"$(printf '%s' "$AUTH_HDR" | sed 's/\\/\\\\/g; s/"/\\"/g')\"${_nl}"
                [ -n "$ACCEPT_HDR" ] && _cfg_k="${_cfg_k}header = \"$(printf '%s' "$ACCEPT_HDR" | sed 's/\\/\\\\/g; s/"/\\"/g')\"${_nl}"
                [ -n "$API_KEY_HDR" ] && _cfg_k="${_cfg_k}header = \"$(printf '%s' "$API_KEY_HDR" | sed 's/\\/\\\\/g; s/"/\\"/g')\"${_nl}"
                if [ "$USE_COND" = "1" ]; then
                    [ -n "$STORED_ETAG" ] && _cfg_k="${_cfg_k}header = \"If-None-Match: $(printf '%s' "$STORED_ETAG" | sed 's/\\/\\\\/g; s/"/\\"/g')\"${_nl}"
                    [ -n "$STORED_LMOD" ] && _cfg_k="${_cfg_k}header = \"If-Modified-Since: $(printf '%s' "$STORED_LMOD" | sed 's/\\/\\\\/g; s/"/\\"/g')\"${_nl}"
                fi
                set -- curl -sS --proto '=https' --proto-redir '=https' -D "$_hdr" -w '%{http_code}' -H "User-Agent: NobiIntegrity" --connect-timeout 15 --max-time 45 -o "$_out" -K -
                [ -z "$API_KEY_HDR" ] && set -- "$@" -L
                _code=$(printf '%s' "$_cfg_k" | bounded 55 "$@" "$_u" 2>/dev/null | tr -d ' \r\n')
                if [ "$_code" = "304" ]; then
                    FETCH_NOT_MODIFIED=1
                    return 0
                fi
                case "$_code" in
                    2[0-9][0-9])
                        if [ -s "$_hdr" ]; then
                            RESP_ETAG=$(tr -d '\r' < "$_hdr" | grep -i '^etag:' 2>/dev/null | tail -1 | sed 's/^[^:]*:[[:space:]]*//; s/[[:space:]]*$//')
                            RESP_LMOD=$(tr -d '\r' < "$_hdr" | grep -i '^last-modified:' 2>/dev/null | tail -1 | sed 's/^[^:]*:[[:space:]]*//; s/[[:space:]]*$//')
                        fi
                        [ -s "$_out" ]
                        return $?
                        ;;
                    *)
                        rm -f "$_out"
                        return 1
                        ;;
                esac
            fi
            ;;
        bb)
            if [ -n "$BB" ]; then
                set -- "$BB" wget -q -T 20 -O "$_out"
                [ -n "$AUTH_HDR" ] && set -- "$@" --header="$AUTH_HDR"
                [ -n "$ACCEPT_HDR" ] && set -- "$@" --header="$ACCEPT_HDR"
                [ -n "$API_KEY_HDR" ] && set -- "$@" --header="$API_KEY_HDR"
                bounded 55 "$@" "$_u" 2>/dev/null
            fi
            ;;
        wget)
            if command -v wget >/dev/null 2>&1; then
                set -- wget -q -T 20 -O "$_out"
                [ -n "$AUTH_HDR" ] && set -- "$@" --header="$AUTH_HDR"
                [ -n "$ACCEPT_HDR" ] && set -- "$@" --header="$ACCEPT_HDR"
                [ -n "$API_KEY_HDR" ] && set -- "$@" --header="$API_KEY_HDR"
                bounded 55 "$@" "$_u" 2>/dev/null
            fi
            ;;
    esac
    [ -s "$_out" ]
}

try_fetch() {
    _o="$1"; _u="$2"
    _first=$(st_get kb_engine)
    # Prefer curl when conditional caching is active so 304 Not Modified short-circuits.
    if [ "$USE_COND" = "1" ] && command -v curl >/dev/null 2>&1; then
        _order="curl $_first bb wget"
    else
        _order="$_first curl bb wget"
    fi
    _tried=""
    for _e in $_order; do
        [ -z "$_e" ] && continue
        case " $_tried " in *" $_e "*) continue ;; esac
        _tried="$_tried $_e"
        if run_engine "$_e" "$_o" "$_u"; then
            [ "$_e" != "$_first" ] && st_set kb_engine "$_e"
            return 0
        fi
    done
    return 1
}

_LOG_URL=$(echo "$FETCH_URL" | sed -E 's/([?&]([Ss][Ee][Cc][Rr][Ee][Tt]|[Aa][Pp][Ii]_?[Kk][Ee][Yy]|[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^&[:space:]'\''"]+/\1[REDACTED]/g')
log "fetching keybox from $SRC_DESC..."
if ! try_fetch "$TMP/raw" "$FETCH_URL"; then
    if [ -n "$RAW_FALLBACK_URL" ]; then
        log "GitHub API failed — trying raw.githubusercontent.com fallback..."
        AUTH_HDR=""; ACCEPT_HDR=""; USE_COND=0
        try_fetch "$TMP/raw" "$RAW_FALLBACK_URL" || { log "download failed from $SRC_DESC ($_LOG_URL)"; exit 1; }
    else
        log "download failed from $SRC_DESC ($_LOG_URL)"
        exit 1
    fi
fi

check_existing_unchanged() {
    _msg="$1"
    if [ -s "$MODPATH/keybox_crl.sh" ]; then
        _uout=$(sh "$MODPATH/keybox_crl.sh" check --fresh "$TARGET" 2>/dev/null)
        if [ "$?" = "10" ]; then
            _rser=$(printf '%s\n' "$_uout" | sed -n 's/^SERIAL=//p' | head -1)
            if sh "$MODPATH/keybox_crl.sh" rotate >/dev/null 2>&1; then
                log "active & remote keybox revoked ($_rser) — rotated to clean backup."
                return 0
            fi
            log "$_msg — active & remote keybox is REVOKED in Google CRL ($_rser)!"
            return 1
        fi
    fi
    log "$_msg"
    return 2
}

if [ "$FETCH_NOT_MODIFIED" = "1" ]; then
    check_existing_unchanged "keybox remote unchanged (HTTP 304 Not Modified)."
    exit $?
fi

if [ ! -s "$TMP/raw" ]; then
    log "downloaded file is empty."
    exit 1
fi

# ---- Smart Content Detection & Decoding ----
# Case 1: Plaintext XML directly (starts with <?xml, <Keybox, or <AndroidAttestation)
if grep -qE '<[Kk]eybox|<AndroidAttestation' "$TMP/raw" 2>/dev/null; then
    tr -d '\r' < "$TMP/raw" > "$TMP/keybox.xml"
# Case 2: GitHub API JSON response (has "content": "...")
elif grep -q '"content":' "$TMP/raw" 2>/dev/null; then
    log "parsing GitHub API JSON payload..."
    sed -n 's/.*"content":[[:space:]]*"//p' "$TMP/raw" | sed 's/\\n//g; s/".*//' | tr -d '\r\n ' > "$TMP/b64"
    if [ -s "$TMP/b64" ] && [ -n "$B64DEC" ]; then
        $B64DEC < "$TMP/b64" > "$TMP/keybox.xml" 2>/dev/null
    fi
# Case 3: Raw base64 encoded text
elif [ -n "$B64DEC" ]; then
    $B64DEC < "$TMP/raw" > "$TMP/keybox.xml" 2>/dev/null
fi

if [ ! -s "$TMP/keybox.xml" ]; then
    log "failed to parse or decode keybox payload."
    exit 1
fi

if ! head -c 4096 "$TMP/keybox.xml" | grep -qiE "<[Kk]eybox|<AndroidAttestation" \
   || ! grep -q '<PrivateKey' "$TMP/keybox.xml" 2>/dev/null \
   || ! grep -q '<Certificate' "$TMP/keybox.xml" 2>/dev/null \
   || ! grep -q 'BEGIN CERTIFICATE' "$TMP/keybox.xml" 2>/dev/null \
   || ! grep -qiE "</[Kk]eybox>|</AndroidAttestation>" "$TMP/keybox.xml" 2>/dev/null; then
    log "decoded payload is not a valid complete keybox XML — discarding."
    exit 1
fi

if [ -n "$B64DEC" ] && command -v od >/dev/null 2>&1; then
    _first_cert_hex=$(awk '/-----BEGIN CERTIFICATE-----/{p=1;next} /-----END CERTIFICATE-----/{exit} p{gsub(/[ \t\r\n]/,""); print}' "$TMP/keybox.xml" 2>/dev/null | $B64DEC 2>/dev/null | od -An -tx1 -N 1 2>/dev/null | tr -d ' \n')
    if [ "$_first_cert_hex" != "30" ]; then
        log "decoded certificate PEM is corrupt (invalid ASN.1 DER) — discarding."
        exit 1
    fi
fi

NEW_XML_HASH=$($SHA256 < "$TMP/keybox.xml" | awk '{print tolower($1)}')

# ---- Change detection ----
if [ -n "$DISK_HASH" ] && [ "$DISK_HASH" = "$NEW_XML_HASH" ]; then
    st_set_multi kb_url_hash "$URL_HASH" kb_remote_sha "$NEW_XML_HASH" kb_etag "$RESP_ETAG" kb_last_mod "$RESP_LMOD"
    check_existing_unchanged "keybox is already up to date."
    exit $?
fi

# ---- Pre-swap fresh CRL check & backup rotation guard ----
if [ -s "$MODPATH/keybox_crl.sh" ]; then
    _crl_out=$(sh "$MODPATH/keybox_crl.sh" check --fresh "$TMP/keybox.xml" 2>/dev/null)
    _cand_crl=$?
    if [ "$_cand_crl" = "10" ]; then
        _rev_ser=$(printf '%s\n' "$_crl_out" | sed -n 's/^SERIAL=//p' | head -1)
        _rev_rsn=$(printf '%s\n' "$_crl_out" | sed -n 's/^REASON=//p' | head -1)
        if [ -s "$TARGET" ]; then
            sh "$MODPATH/keybox_crl.sh" check "$TARGET" >/dev/null 2>&1
            if [ "$?" != "10" ]; then
                log "remote keybox is revoked in Google CRL (${_rev_ser:-serial}: ${_rev_rsn:-REVOKED}) — preserving valid local keybox."
                exit 1
            fi
        fi
        if sh "$MODPATH/keybox_crl.sh" rotate >/dev/null 2>&1; then
            log "remote keybox is revoked in Google CRL (${_rev_ser:-serial}) — rotated to clean backup keybox."
            exit 0
        fi
        log "remote keybox is revoked in Google CRL (${_rev_ser:-serial}: ${_rev_rsn:-REVOKED}) — rejecting swap."
        exit 1
    fi
    if [ -s "$TARGET" ] && [ "${_cand_crl:-0}" != "10" ]; then
        sh "$MODPATH/keybox_crl.sh" check "$TARGET" >/dev/null 2>&1
        _tgt_crl=$?
        if [ "$_tgt_crl" = "0" ] && [ -n "${AS_DIR:-}" ]; then
            cp -f "$TARGET" "$AS_DIR/keybox_backup.xml" 2>/dev/null
            chmod 600 "$AS_DIR/keybox_backup.xml" 2>/dev/null
        fi
    fi
fi

# ---- Atomic replace ----
mv -f "$TMP/keybox.xml" "$TARGET" || { log "failed to update $TARGET"; exit 1; }
chmod 600 "$TARGET"
st_set_multi kb_url_hash "$URL_HASH" kb_remote_sha "$NEW_XML_HASH" kb_etag "$RESP_ETAG" kb_last_mod "$RESP_LMOD" keybox_name "$SRC_DESC" keybox_revoked 0 keybox_revoked_reason "" keybox_revoked_serial "" keybox_crl_checked "" keybox_days_left "" keybox_expiry "" keybox_serials ""
log "$TARGET updated successfully ($(wc -c < "$TARGET") bytes)."
[ -s "$MODPATH/keybox_crl.sh" ] && sh "$MODPATH/keybox_crl.sh" check "$TARGET" >/dev/null 2>&1
[ "${NOBI_NO_KILLPI:-0}" != "1" ] && command -v as_killpi >/dev/null 2>&1 && as_killpi

_md=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -f "$_md/attest.sh" ] || _md=/data/adb/modules/tricky_store
if [ -f "$_md/attest.sh" ]; then
    ( MODPATH="$_md"; . "$_md/attest.sh" 2>/dev/null
      command -v attest_notify >/dev/null 2>&1 && attest_notify ) >/dev/null 2>&1
fi
exit 0
