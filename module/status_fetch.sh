#!/system/bin/sh
# Nobi_Integrity_Fix — Local Status Indicator (v1.0.2)
# Evaluates local keybox and attestation health without leaking telemetry.
# Displays clean 3-color status dots and certificate expiry countdown on the Root Manager card.

case "$0" in
    */*) MODPATH="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}" ;;
    *)   MODPATH="${MODPATH:-/data/adb/modules/tricky_store}" ;;
esac
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
PROP="$MODPATH/module.prop"
BASE_FILE="$MODPATH/description.txt"
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh"

MODE="${1:-auto}"
[ -f "$PROP" ] || exit 1

if [ -f "$MODPATH/disable" ] && [ -f "$CONFIG_DIR/nobi/boot_guard" ] && grep -q '^auto_disabled=1' "$CONFIG_DIR/nobi/boot_guard" 2>/dev/null; then
    exit 0
fi

_write_desc() {
    _want="$1"
    _have=$(grep -m1 '^description=' "$PROP")
    [ "$_have" = "$_want" ] && return 0
    _tmp="${PROP}.tmp.$$"
    awk -v new="$_want" '!done && /^description=/ { print new; done=1; next } { print }' "$PROP" > "$_tmp" && mv -f "$_tmp" "$PROP" || rm -f "$_tmp"
}

# Strip mode: reset to baseline
if [ "$MODE" = "strip" ]; then
    _write_desc "description=🟢🟢🟢 [STRONG] · Keybox verified active"
    exit 0
fi

# Reset mode: static neutral description (used when status_indicator=0)
if [ "$MODE" = "reset" ]; then
    _ver=$(grep -m1 '^version=' "$PROP" 2>/dev/null | cut -d= -f2-)
    _write_desc "description=TEE Keybox & PIF Pipeline (${_ver:-v1.0.0}) · Tap Action to inspect"
    exit 0
fi

KB_FILE="$CONFIG_DIR/keybox.xml"

# 1b precheck: refresh live CRL state even if status_indicator=0
if [ "$MODE" = "manual" ] && [ -s "$KB_FILE" ] && [ -s "$MODPATH/keybox_crl.sh" ]; then
    sh "$MODPATH/keybox_crl.sh" check --fresh "$KB_FILE" >/dev/null 2>&1
elif [ "$MODE" = "hourly" ] && [ -s "$KB_FILE" ] && [ -s "$MODPATH/keybox_crl.sh" ]; then
    sh "$MODPATH/keybox_crl.sh" check "$KB_FILE" >/dev/null 2>&1
fi

# Respect status_indicator=0 across auto, hourly, and manual updates
if command -v as_on >/dev/null 2>&1 && ! as_on status_indicator; then
    exit 0
fi

# 1. Missing or Invalid Keybox Check
if [ ! -s "$KB_FILE" ]; then
    _write_desc "description=🔴🔴🔴 [FAILED] · Keybox missing · Tap Action to fix"
    exit 0
fi

if ! head -c 4096 "$KB_FILE" | grep -qiE '<[Kk]eybox|<AndroidAttestation' \
   || ! grep -q '<PrivateKey' "$KB_FILE" 2>/dev/null \
   || ! grep -q '<Certificate' "$KB_FILE" 2>/dev/null \
   || ! grep -q 'BEGIN CERTIFICATE' "$KB_FILE" 2>/dev/null \
   || ! grep -qiE '</[Kk]eybox>|</AndroidAttestation>' "$KB_FILE" 2>/dev/null; then
    _write_desc "description=🔴🔴🔴 [INVALID] · Invalid keybox.xml · Tap Action to fix"
    exit 0
fi

# 1b. CRL Revocation Check (state already refreshed above for manual/hourly)
if command -v st_get >/dev/null 2>&1 && [ "$(st_get keybox_revoked 2>/dev/null)" = "1" ]; then
    _rev_reason=$(st_get keybox_revoked_reason 2>/dev/null)
    _write_desc "description=🔴🔴🔴 [REVOKED] · Keybox revoked (${_rev_reason:-CRL}) · Tap Action to sync"
    exit 0
fi

# 2. Extract Expiration Status
DAYS_LEFT=""
EXP_DATE=""

# Method A: Try openssl if available on device (inspect ALL certificates in keybox, pick earliest expiry)
if command -v openssl >/dev/null 2>&1; then
    _enddates=$(
        awk '{ gsub(/\r/, ""); gsub(/-----BEGIN CERTIFICATE-----/, "\n&\n"); gsub(/-----END CERTIFICATE-----/, "\n&\n"); print }' "$KB_FILE" 2>/dev/null | \
        {
            _in=0; _cur=""
            while IFS= read -r _ln; do
                case "$_ln" in
                    *-----BEGIN\ CERTIFICATE-----*) _in=1; _cur="$_ln" ;;
                    *-----END\ CERTIFICATE-----*)
                        if [ "$_in" = "1" ]; then
                            printf '%s\n%s\n' "$_cur" "$_ln" | openssl x509 -enddate -noout 2>/dev/null
                        fi
                        _in=0; _cur="" ;;
                    *) [ "$_in" = "1" ] && _cur="${_cur}
${_ln}" ;;
                esac
            done
        } | sed -n 's/^notAfter=//p'
    )
    if [ -n "$_enddates" ]; then
        _parsed=$(printf '%s\n' "$_enddates" | awk '
            BEGIN {
                M["Jan"]=1; M["Feb"]=2; M["Mar"]=3; M["Apr"]=4; M["May"]=5; M["Jun"]=6;
                M["Jul"]=7; M["Aug"]=8; M["Sep"]=9; M["Oct"]=10; M["Nov"]=11; M["Dec"]=12;
                has_min = 0; min_sec = 0; min_iso = "";
            }
            NF {
                n = split($0, p, /[[:space:]]+/);
                if (n < 4 || !(p[1] in M)) next;
                m = M[p[1]]; d = p[2] + 0; y = p[4] + 0;
                split(p[3], t, ":"); hh = t[1] + 0; mm = t[2] + 0; ss = t[3] + 0;
                y2 = y - (m <= 2 ? 1 : 0);
                era = int(y2 / 400); yoe = y2 - era * 400;
                doy = int((153 * (m + (m > 2 ? -3 : 9)) + 2) / 5) + d - 1;
                doe = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy;
                days = era * 146097 + doe - 719468;
                sec = days * 86400 + hh * 3600 + mm * 60 + ss;
                iso = sprintf("%04d-%02d-%02d", y, m, d);
                if (!has_min || sec < min_sec) {
                    has_min = 1; min_sec = sec; min_iso = iso;
                }
            }
            END {
                if (has_min) printf "%.0f %s\n", min_sec, min_iso;
            }
        ' 2>/dev/null)
        _exp_sec=${_parsed%% *}
        _iso_date=${_parsed#* }
        if [ -n "$_exp_sec" ] && [ "$_exp_sec" != "$_parsed" ]; then
            _now_sec=$(date +%s 2>/dev/null || busybox date +%s 2>/dev/null)
            case "$_now_sec" in
                ''|*[!0-9]*) ;;
                *)
                    DAYS_LEFT=$(( (_exp_sec - _now_sec) / 86400 ))
                    EXP_DATE="$_iso_date"
                    ;;
            esac
        fi
    fi
fi

# Method B: Read cached state from WebUI ASN.1 parser
if [ -z "$DAYS_LEFT" ] && command -v st_get >/dev/null 2>&1; then
    DAYS_LEFT=$(st_get keybox_days_left 2>/dev/null)
    EXP_DATE=$(st_get keybox_expiry 2>/dev/null)
fi

case "${DAYS_LEFT#-}" in
    ''|*[!0-9]*) DAYS_LEFT="" ;;
esac

# 3. Formulate Clean Status Description
if [ -n "$DAYS_LEFT" ]; then
    if [ "$DAYS_LEFT" -lt 0 ]; then
        _ago=$(( 0 - DAYS_LEFT ))
        want="description=🔴🔴🔴 [EXPIRED] · Keybox expired ${_ago}d ago (${EXP_DATE:-expired})"
    elif [ "$DAYS_LEFT" -le 3 ]; then
        want="description=🟡🟡🟡 [WARNING] · Keybox expires in ${DAYS_LEFT}d (${EXP_DATE})"
    else
        want="description=🟢🟢🟢 [STRONG] · Keybox active · Expires in ${DAYS_LEFT}d (${EXP_DATE})"
    fi
else
    want="description=🟢🟢🟢 [STRONG] · Keybox active · Tap Action to inspect"
fi

_write_desc "$want"
exit 0
