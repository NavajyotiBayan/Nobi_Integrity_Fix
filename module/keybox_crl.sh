#!/system/bin/sh
# Nobi_Integrity_Fix — Google Attestation CRL Checker & Backup Keybox Rotator
#
# Usage:
#   sh keybox_crl.sh check [--fresh] [keybox.xml]
#   sh keybox_crl.sh rotate
#   sh keybox_crl.sh serials [keybox.xml]
#
# Exit codes for `check`:
#   0   not revoked (or clean)
#   10  REVOKED in Google's attestation status list
#   1   check failed (offline, invalid file, or no serials extracted)

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
case "$0" in
    */*) MODPATH="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}" ;;
    *)   MODPATH="${MODPATH:-/data/adb/modules/tricky_store}" ;;
esac
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh" && as_init

CRL_URL="https://android.googleapis.com/attestation/status"
CRL_CACHE="${AS_DIR:-$CONFIG_DIR/nobi}/crl_cache.json"
BACKUP_KB="${AS_DIR:-$CONFIG_DIR/nobi}/keybox_backup.xml"
TARGET_KB="$CONFIG_DIR/keybox.xml"
CRL_TTL=21600  # 6 hours

BB=""
for bb in /data/adb/ksu/bin/busybox /data/adb/magisk/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox "$(command -v busybox 2>/dev/null)"; do
    [ -n "$bb" ] && [ -x "$bb" ] && BB="$bb" && break
done

TO=""
if timeout -k 1 5 true >/dev/null 2>&1; then TO="timeout -k 2"
elif timeout 5 true >/dev/null 2>&1; then TO="timeout"
elif [ -n "$BB" ] && "$BB" timeout -k 1 5 true >/dev/null 2>&1; then TO="$BB timeout -k 2"
elif [ -n "$BB" ] && "$BB" timeout 5 true >/dev/null 2>&1; then TO="$BB timeout"
fi
bounded() { _b="$1"; shift; if [ -n "$TO" ]; then $TO "$_b" "$@"; else "$@"; fi; }

_norm_hex() {
    printf '%s' "$1" | tr 'A-F' 'a-f' | tr -cd '0-9a-f' | sed 's/^0*//'
}

_b64_decode() {
    if echo dGVzdA== | base64 -d >/dev/null 2>&1; then
        base64 -d 2>/dev/null
    elif [ -n "$BB" ] && echo dGVzdA== | "$BB" base64 -d >/dev/null 2>&1; then
        "$BB" base64 -d 2>/dev/null
    else
        return 1
    fi
}

# Extract normalized hex serials from all X.509 PEM certificates in $1
extract_serials() {
    _kb="$1"
    [ -s "$_kb" ] || return 1
    _out=""

    # Method A: openssl if present
    if command -v openssl >/dev/null 2>&1; then
        _tmp_c=$(awk '
            /-----BEGIN CERTIFICATE-----/ { p=1; buf="" }
            p { buf = buf $0 "\n" }
            /-----END CERTIFICATE-----/ {
                cmd = "openssl x509 -serial -noout 2>/dev/null"
                print buf | cmd
                close(cmd)
                p=0
            }
        ' "$_kb" 2>/dev/null | sed -n 's/^serial=//p')
        for _s in $_tmp_c; do
            _n=$(_norm_hex "$_s")
            [ -n "$_n" ] && _out="$_out $_n"
        done
    fi

    # Method B: portable POSIX/Toybox awk ASN.1 DER serial parser (works without openssl)
    if [ -z "$_out" ] && command -v od >/dev/null 2>&1; then
        _b64file=$(as_tmp "crl_b64.$$")
        awk '/-----BEGIN CERTIFICATE-----/{p=1; next} /-----END CERTIFICATE-----/{print "---END---"; p=0; next} p{gsub(/[ \t\r]/,""); print}' "$_kb" 2>/dev/null > "$_b64file"
        _cur=""
        while IFS= read -r _ln; do
            if [ "$_ln" = "---END---" ]; then
                if [ -n "$_cur" ]; then
                    _hex=$(printf '%s' "$_cur" | _b64_decode | od -An -tx1 -v 2>/dev/null | tr -s ' \n' ' ')
                    _s=$(printf '%s\n' "$_hex" | awk '
                        function h2d(s,   i,c,v) {
                            v=0; s=tolower(s)
                            for(i=1;i<=length(s);i++){
                                c=index("0123456789abcdef", substr(s,i,1))-1
                                if(c>=0) v=v*16+c
                            }
                            return v
                        }
                        function lskip(a, p,   b) {
                            b=h2d(a[p]); if(b<128) return p+1; return p+1+(b-128)
                        }
                        {
                            n=split($0, a, " "); p=1
                            while(p<=n && a[p]=="") p++
                            if(p>n || a[p]!="30") exit
                            p=lskip(a, p+1)
                            if(a[p]!="30") exit
                            p=lskip(a, p+1)
                            if(tolower(a[p])=="a0") { p=p+2+h2d(a[p+1]) }
                            if(a[p]!="02") exit
                            slen=h2d(a[p+1]); p=p+2; out=""
                            for(i=0;i<slen && (p+i)<=n;i++) out=out tolower(a[p+i])
                            print out
                        }
                    ' 2>/dev/null)
                    _n=$(_norm_hex "$_s")
                    [ -n "$_n" ] && _out="$_out $_n"
                fi
                _cur=""
            else
                _cur="${_cur}${_ln}"
            fi
        done < "$_b64file"
        rm -f "$_b64file"
    fi

    # Method C: fallback to WebUI-cached serials when checking active TARGET_KB
    if [ -z "$_out" ] && [ "$_kb" = "$TARGET_KB" ] && command -v st_get >/dev/null 2>&1; then
        for _s in $(st_get keybox_serials 2>/dev/null | tr ',' ' '); do
            _n=$(_norm_hex "$_s")
            [ -n "$_n" ] && _out="$_out $_n"
        done
    fi

    _out=$(printf '%s\n' $_out | awk 'NF && !seen[$0]++' | tr '\n' ' ')
    [ -n "$_out" ] || return 1
    printf '%s\n' "$_out"
}

fetch_crl() {
    _force="${1:-0}"
    _now=$(date +%s 2>/dev/null || echo 0)
    if [ "$_force" != "1" ] && [ -s "$CRL_CACHE" ]; then
        _mtime=$(stat -c %Y "$CRL_CACHE" 2>/dev/null || echo 0)
        if [ "$_now" -gt 0 ] && [ "$_mtime" -gt 0 ] && [ $(( _now - _mtime )) -lt "$CRL_TTL" ]; then
            return 0
        fi
    fi

    _tmp=$(as_tmp "crl.$$.json")
    _hdr=$(as_tmp "crl.$$.hdr")
    rm -f "$_tmp" "$_hdr"

    _crl_etag=""
    if [ "$_force" != "1" ] && [ -s "$CRL_CACHE" ] && command -v st_get >/dev/null 2>&1; then
        _crl_etag=$(st_get crl_etag 2>/dev/null)
    fi

    # Google's CRL endpoint serves public, max-age=86400; append cache-buster so
    # fresh checks never read a 24h-stale CDN edge copy missing new revocations.
    _cb="${_now:-0}"
    [ "$_cb" = "0" ] && _cb="$$"
    _fetch_url="${CRL_URL}?_cb=${_cb}"

    if command -v curl >/dev/null 2>&1; then
        set -- curl -sSL --proto '=https' --proto-redir '=https' -D "$_hdr" -w '%{http_code}' -H "Cache-Control: no-cache" -H "Pragma: no-cache" --connect-timeout 10 --max-time 18 -o "$_tmp"
        [ -n "$_crl_etag" ] && set -- "$@" -H "If-None-Match: ${_crl_etag}"
        _code=$(bounded 20 "$@" "$_fetch_url" 2>/dev/null | tr -d ' \r\n')
        if [ "$_code" = "304" ] && [ -s "$CRL_CACHE" ]; then
            touch "$CRL_CACHE" 2>/dev/null || :
            rm -f "$_tmp" "$_hdr"
            return 0
        fi
        case "$_code" in
            2[0-9][0-9]) ;;
            *) rm -f "$_tmp" ;;
        esac
    fi
    if [ ! -s "$_tmp" ] && [ -n "$BB" ]; then
        bounded 20 "$BB" wget -q -T 15 --header="Cache-Control: no-cache" -O "$_tmp" "$_fetch_url" 2>/dev/null
    fi
    if [ ! -s "$_tmp" ] && command -v wget >/dev/null 2>&1; then
        bounded 20 wget -q -T 15 --header="Cache-Control: no-cache" -O "$_tmp" "$_fetch_url" 2>/dev/null
    fi

    if [ -s "$_tmp" ] && grep -q '"entries"' "$_tmp" 2>/dev/null; then
        mkdir -p "$(dirname "$CRL_CACHE")" 2>/dev/null
        mv -f "$_tmp" "$CRL_CACHE"
        chmod 600 "$CRL_CACHE" 2>/dev/null
        if [ -s "$_hdr" ] && command -v st_set >/dev/null 2>&1; then
            _new_etag=$(tr -d '\r' < "$_hdr" | grep -i '^etag:' 2>/dev/null | tail -1 | sed 's/^[^:]*:[[:space:]]*//; s/[[:space:]]*$//')
            [ -n "$_new_etag" ] && st_set crl_etag "$_new_etag"
        fi
        rm -f "$_hdr"
        return 0
    fi
    rm -f "$_tmp" "$_hdr"
    # Fresh live checks (--fresh) must report fetch_failed when offline instead of
    # passing against an arbitrarily old CRL cache.
    [ "$_force" != "1" ] && [ -s "$CRL_CACHE" ] && return 0
    return 1
}

check_crl() {
    _fresh=0
    [ "${1:-}" = "--fresh" ] && { _fresh=1; shift; }
    _kb="${1:-$TARGET_KB}"
    if [ ! -s "$_kb" ]; then
        [ "$_kb" = "$TARGET_KB" ] && command -v st_set_multi >/dev/null 2>&1 && \
            st_set_multi keybox_revoked 0 keybox_revoked_reason "" keybox_revoked_serial "" keybox_crl_checked ""
        echo "REVOKED=0"
        echo "ERROR=no_keybox"
        return 1
    fi

    _serials=$(extract_serials "$_kb") || {
        [ "$_kb" = "$TARGET_KB" ] && command -v st_set_multi >/dev/null 2>&1 && \
            st_set_multi keybox_revoked 0 keybox_revoked_reason "" keybox_revoked_serial "" keybox_crl_checked ""
        echo "REVOKED=0"
        echo "ERROR=no_serials"
        return 1
    }

    fetch_crl "$_fresh" || {
        echo "REVOKED=0"
        echo "ERROR=fetch_failed"
        return 1
    }

    # Single-pass awk check across all certificate serials (hex + arbitrary-precision dec)
    _match=$(awk -v serials="$_serials" '
        function hex_to_dec(h,   i,c,j,carry,v,dec,nextd) {
            h = tolower(h); gsub(/^0+/, "", h); if (h == "") return "0"
            dec = "0"
            for (i = 1; i <= length(h); i++) {
                c = index("0123456789abcdef", substr(h, i, 1)) - 1
                if (c < 0) continue
                carry = c; nextd = ""
                for (j = length(dec); j >= 1; j--) {
                    v = substr(dec, j, 1) * 16 + carry
                    nextd = (v % 10) nextd
                    carry = int(v / 10)
                }
                while (carry > 0) {
                    nextd = (carry % 10) nextd
                    carry = int(carry / 10)
                }
                sub(/^0+/, "", nextd)
                dec = (nextd == "" ? "0" : nextd)
            }
            return dec
        }
        BEGIN {
            n = split(serials, arr, /[[:space:]]+/)
            for (i = 1; i <= n; i++) {
                s = tolower(arr[i]); gsub(/[^0-9a-f]/, "", s); gsub(/^0+/, "", s)
                if (s == "") continue
                T[s] = s
                d = hex_to_dec(s)
                if (d != "") T[d] = s
            }
            found = 0; hit = ""; reason = ""
        }
        {
            if (found) {
                if (/"reason"[[:space:]]*:/) {
                    r = $0; sub(/.*"reason"[[:space:]]*:[[:space:]]*"/, "", r); sub(/".*/, "", r)
                    reason = r
                    exit
                }
                if (/\}/) exit
                next
            }
            if ($0 ~ /^[[:space:]]*"[0-9a-fA-F]+"[[:space:]]*:/) {
                k = $0; sub(/^[[:space:]]*"/, "", k); sub(/".*/, "", k)
                k = tolower(k); sub(/^0+/, "", k); if (k == "") k = "0"
                if (k in T) {
                    hit = T[k]
                    if (/"reason"[[:space:]]*:/) {
                        r = $0; sub(/.*"reason"[[:space:]]*:[[:space:]]*"/, "", r); sub(/".*/, "", r)
                        reason = r
                        exit
                    }
                    found = 1
                    next
                }
            } else {
                low = tolower($0)
                for (tok in T) {
                    if (match(low, "\"0*" tok "\"[[:space:]]*:")) {
                        hit = T[tok]
                        tail = substr($0, RSTART + RLENGTH, 320)
                        sub(/\}.*/, "", tail)
                        if (match(tail, /"reason"[[:space:]]*:[[:space:]]*"[^"]*"/)) {
                            r = substr(tail, RSTART, RLENGTH)
                            sub(/.*"reason"[[:space:]]*:[[:space:]]*"/, "", r); sub(/".*/, "", r)
                            reason = r
                        }
                        exit
                    }
                }
            }
        }
        END {
            if (hit != "") printf "%s\t%s\n", hit, (reason != "" ? reason : "REVOKED")
        }
    ' "$CRL_CACHE" 2>/dev/null)

    _hit="${_match%%	*}"
    _reason="${_match#*	}"
    [ -z "$_hit" ] && _reason=""

    _now=$(date +%s 2>/dev/null || echo 0)
    if [ -n "$_hit" ]; then
        if [ "$_kb" = "$TARGET_KB" ] && command -v st_set_multi >/dev/null 2>&1; then
            st_set_multi keybox_revoked 1 keybox_revoked_reason "${_reason:-REVOKED}" keybox_revoked_serial "$_hit" keybox_crl_checked "$_now"
        fi
        echo "REVOKED=1"
        echo "SERIAL=$_hit"
        echo "REASON=${_reason:-REVOKED}"
        return 10
    fi

    if [ "$_kb" = "$TARGET_KB" ] && command -v st_set_multi >/dev/null 2>&1; then
        st_set_multi keybox_revoked 0 keybox_revoked_reason "" keybox_revoked_serial "" keybox_crl_checked "$_now"
    fi
    echo "REVOKED=0"
    echo "SERIALS=$_serials"
    return 0
}

rotate_backup() {
    [ -s "$BACKUP_KB" ] || { echo "ERR: no backup keybox available"; return 1; }
    if ! head -c 4096 "$BACKUP_KB" | grep -qiE '<[Kk]eybox|<AndroidAttestation' \
       || ! grep -q '<PrivateKey' "$BACKUP_KB" 2>/dev/null \
       || ! grep -q '<Certificate' "$BACKUP_KB" 2>/dev/null \
       || ! grep -q 'BEGIN CERTIFICATE' "$BACKUP_KB" 2>/dev/null \
       || ! grep -qiE '</[Kk]eybox>|</AndroidAttestation>' "$BACKUP_KB" 2>/dev/null; then
        echo "ERR: invalid or incomplete backup keybox"
        return 1
    fi
    if command -v openssl >/dev/null 2>&1; then
        _bpem=$(awk '/-----BEGIN CERTIFICATE-----/{p=1} p{print} /-----END CERTIFICATE-----/{exit}' "$BACKUP_KB" 2>/dev/null)
        if [ -n "$_bpem" ] && ! printf '%s\n' "$_bpem" | openssl x509 -checkend 0 -noout >/dev/null 2>&1; then
            echo "ERR: backup keybox is expired"
            return 1
        fi
    fi
    check_crl "$BACKUP_KB" >/dev/null 2>&1
    _b_crl_rc=$?
    [ "$_b_crl_rc" = "10" ] && { echo "ERR: backup keybox is also revoked"; return 1; }

    cp -f "$BACKUP_KB" "$TARGET_KB.tmp.$$" 2>/dev/null && mv -f "$TARGET_KB.tmp.$$" "$TARGET_KB" || { rm -f "$TARGET_KB.tmp.$$"; return 1; }
    chmod 600 "$TARGET_KB"
    _rot_chk=""
    [ "$_b_crl_rc" = "0" ] && _rot_chk=$(date +%s 2>/dev/null || echo 1)
    if command -v st_set_multi >/dev/null 2>&1; then
        st_set_multi keybox_revoked 0 keybox_revoked_reason "" keybox_revoked_serial "" keybox_crl_checked "$_rot_chk" keybox_name "Backup Keybox" keybox_days_left "" keybox_expiry "" keybox_serials ""
    fi
    command -v as_killpi >/dev/null 2>&1 && as_killpi
    if [ -f "$MODPATH/attest.sh" ]; then
        ( . "$MODPATH/attest.sh" 2>/dev/null; command -v attest_notify >/dev/null 2>&1 && attest_notify ) >/dev/null 2>&1
    fi
    [ -s "$MODPATH/status_fetch.sh" ] && sh "$MODPATH/status_fetch.sh" auto >/dev/null 2>&1
    echo "OK: rotated to backup keybox"
    return 0
}

case "${1:-check}" in
    serials) shift; extract_serials "${1:-$TARGET_KB}" ;;
    check)   shift; check_crl "$@" ;;
    rotate)  rotate_backup ;;
    *)       echo "Usage: keybox_crl.sh {check [--fresh] [file]|rotate|serials [file]}"; exit 1 ;;
esac
