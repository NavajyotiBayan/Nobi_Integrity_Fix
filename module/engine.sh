#!/system/bin/sh
# Play Integrity engine adapter — PlayIntegrityFork.
#
# The shared module scripts never touch a pif file directly; they go through the
# adapter functions here so action.sh, service.sh, pif_native_fetch.sh, and
# customize.sh stay cleanly decoupled from engine specifics.
#
# Fork's zygisk reads custom.pif.prop, which only its own migrate.sh can produce
# from a pif.prop. Its spoof flags are numeric.

ENGINE=fork
ENGINE_NAME="PlayIntegrityFork"

# Upstream files (from the PIF zip) that customize.sh installs.
ENGINE_FILES="autopif4.sh killpi.sh migrate.sh common_setup.sh example.pif.prop app_replace_list.txt"

# Prop files the STRONG flags are enforced on, module dir first.
engine_pif_targets() {
    echo "$MODPATH/custom.pif.prop $MODPATH/pif.prop \
          $CONFIG_DIR/custom.pif.prop $CONFIG_DIR/pif.prop"
}

# STRONG spoof defaults, in this engine's naming (Fork uses numeric 1/0).
#   spoofProvider=0        leave the keystore provider alone — TEESimulator-RS
#                          supplies the hardware-attested one STRONG needs.
#   spoofVendingFinger=1   Play Store build spoof (Android 13+, off on SDK <=32).
# Any key can still be overridden via WebUI System -> nobi/spoof.conf, and
# engine_enforce_spoof re-applies these across boot and refresh cycles.
engine_spoof_defaults() {
    _svf=1
    _sdk=$(getprop ro.build.version.sdk 2>/dev/null)
    case "$_sdk" in ''|*[!0-9]*) : ;; *) [ "$_sdk" -le 32 ] && _svf=0 ;; esac
    echo "spoofProvider=0 spoofVendingFinger=$_svf spoofBuild=1 spoofProps=1 spoofSignature=0 spoofVendingSdk=0"
}

# Effective value for a spoof key: the spoof.conf override if present, else the
# STRONG default passed in $2.
engine_spoof_val() {
    _ov=$(sed -n "s/^$1=//p" "$CONFIG_DIR/nobi/spoof.conf" 2>/dev/null | head -1 | tr -d ' \t\r')
    [ -n "$_ov" ] && echo "$_ov" || echo "$2"
}

# Space-separated key=value list with overrides applied (for engine_enforce_spoof).
engine_spoof_kv() {
    _defs=$(engine_spoof_defaults)
    _conf="$CONFIG_DIR/nobi/spoof.conf"
    if [ ! -s "$_conf" ]; then
        echo $_defs
        return 0
    fi
    if command -v awk >/dev/null 2>&1; then
        _out=$(awk -v defs="$_defs" '
            BEGIN {
                n = split(defs, a, " ")
                for (i = 1; i <= n; i++) {
                    eq = index(a[i], "=")
                    if (eq > 0) {
                        k = substr(a[i], 1, eq - 1)
                        K[i] = k; V[k] = substr(a[i], eq + 1)
                    }
                }
            }
            /^[A-Za-z0-9_]+=/ {
                gsub(/[ \t\r]/, "", $0)
                eq = index($0, "=")
                k = substr($0, 1, eq - 1)
                v = substr($0, eq + 1)
                if ((k in V) && v ~ /^[0-9]+$/) V[k] = v
            }
            END {
                for (i = 1; i <= n; i++) {
                    k = K[i]
                    if (k != "") printf "%s%s=%s", (i > 1 ? " " : ""), k, V[k]
                }
            }
        ' "$_conf" 2>/dev/null)
        [ -n "$_out" ] && { echo "$_out"; return 0; }
    fi
    _out=""
    for _kv in $_defs; do
        _out="$_out ${_kv%=*}=$(engine_spoof_val "${_kv%=*}" "${_kv#*=}")"
    done
    echo $_out
}

# Same list, one per line — appended to a freshly fetched fingerprint.
engine_spoof_block() {
    for _kv in $(engine_spoof_kv); do echo "$_kv"; done
}

# engine_install_pif SRC — put a fingerprint where the zygisk reads it.
# Non-zero when this engine can't consume SRC, so callers fall through to the
# next fingerprint source instead of reporting a success that never landed.
engine_install_pif() {
    _src="$1"
    [ -s "$_src" ] || return 1
    [ -f "$MODPATH/migrate.sh" ] || return 1
    cp -f "$_src" "$MODPATH/pif.prop" 2>/dev/null || return 1
    _bak_pif=""
    if [ -s "$MODPATH/custom.pif.prop" ]; then
        _bak_pif="$MODPATH/custom.pif.prop.bak.$$"
        cp -f "$MODPATH/custom.pif.prop" "$_bak_pif" 2>/dev/null || _bak_pif=""
    fi
    rm -f "$MODPATH/custom.pif.json" 2>/dev/null
    _tmp_pif="$MODPATH/custom.pif.prop.tmp.$$"
    rm -f "$_tmp_pif" 2>/dev/null
    # A file that is already a finished custom.pif.prop comes in two shapes,
    # and upstream migrate.sh refuses BOTH with "No migration required" (exit 1,
    # writes nothing) — which surfaced as "engine rejected the fingerprint":
    #   1. the advanced style, with *api_level / *.build.id System-Property lines
    #   2. the plain style that already carries populated ro.* System Properties
    #      (ro.build.fingerprint=google/… etc.) — the layout of example.pif.prop
    #      and of the canary-miner / Pixel-beta pif.prop files the WebUI imports.
    # Either way the Fork zygisk reads it verbatim, so use it as-is. Only run
    # migrate.sh for a raw pif.prop/json that still lacks the ro.* lines (what
    # pif_native_fetch.sh / a bare pif.json produces); an EMPTY ro.build.fingerprint=
    # (the blank template) does not count as finished, hence the [^[:space:]] guard.
    if grep -qE '^[[:space:]]*#?[[:space:]]*\*(api_level|\.build\.id)=' "$MODPATH/pif.prop" 2>/dev/null \
       || grep -qE '^[[:space:]]*ro\.build\.fingerprint=[^[:space:]]' "$MODPATH/pif.prop" 2>/dev/null; then
        cp -f "$MODPATH/pif.prop" "$_tmp_pif" 2>/dev/null && mv -f "$_tmp_pif" "$MODPATH/custom.pif.prop" 2>/dev/null
    elif grep -q '^FINGERPRINT=[^/[:space:]]*/[^/[:space:]]*/[^:[:space:]]*:[^/[:space:]]*/[^/[:space:]]*/[^:[:space:]]*:[^/[:space:]]*/' "$MODPATH/pif.prop" 2>/dev/null; then
        # Expand minimal 7-key .pif.prop (e.g. Form Mode or bundled profiles) into the
        # clean wildcard custom.pif.prop layout directly without migrate.sh's legacy
        # ro.board.first_api_level=32 rewrite.
        _fp=$(grep -m1 '^FINGERPRINT=' "$MODPATH/pif.prop" | cut -d= -f2- | tr -d '"\r')
        _mfg=$(grep -m1 '^MANUFACTURER=' "$MODPATH/pif.prop" | cut -d= -f2- | tr -d '"\r')
        _mdl=$(grep -m1 '^MODEL=' "$MODPATH/pif.prop" | cut -d= -f2- | tr -d '"\r')
        _sp=$(grep -m1 '^SECURITY_PATCH=' "$MODPATH/pif.prop" | cut -d= -f2- | tr -d '"\r')
        _sdk=$(grep -m1 '^DEVICE_INITIAL_SDK_INT=' "$MODPATH/pif.prop" | cut -d= -f2- | tr -d '"\r')
        _f1=${_fp%%:*}; _rest=${_fp#*:}; _f2=${_rest%%:*}; _f3=${_rest#*:}
        _brand=${_f1%%/*}; _t=${_f1#*/}; _prod=${_t%%/*}; _dev=${_t#*/}
        _rel=${_f2%%/*}; _t2=${_f2#*/}; _id=${_t2%%/*}; _inc=${_t2#*/}
        _type=${_f3%%/*}; _tags=${_f3#*/}
        _sdk=${_sdk:-33}
        {
            echo "# Build Fields"
            [ -n "$_mfg" ] && echo "MANUFACTURER=$_mfg"
            [ -n "$_mdl" ] && echo "MODEL=$_mdl"
            echo "FINGERPRINT=$_fp"
            echo "BRAND=$_brand"
            echo "PRODUCT=$_prod"
            echo "DEVICE=$_dev"
            echo "RELEASE=$_rel"
            echo "ID=$_id"
            echo "INCREMENTAL=$_inc"
            echo "TYPE=$_type"
            echo "TAGS=$_tags"
            [ -n "$_sp" ] && echo "SECURITY_PATCH=$_sp"
            echo "DEVICE_INITIAL_SDK_INT=$_sdk"
            echo ""
            echo "# System Properties"
            echo "*.build.id=$_id"
            [ -n "$_sp" ] && echo "*.security_patch=$_sp"
            echo "*api_level=$_sdk"
            echo ""
            echo "# Advanced Settings"
            engine_spoof_block
            echo "verboseLogs=0"
        } > "$_tmp_pif" 2>/dev/null && [ -s "$_tmp_pif" ] && mv -f "$_tmp_pif" "$MODPATH/custom.pif.prop" 2>/dev/null
    else
        sh "$MODPATH/migrate.sh" -i -a "$MODPATH/pif.prop" >/dev/null 2>&1 || {
            [ -n "$_bak_pif" ] && mv -f "$_bak_pif" "$MODPATH/custom.pif.prop" 2>/dev/null
            rm -f "$_tmp_pif" 2>/dev/null
            return 1
        }
    fi
    rm -f "$_tmp_pif" 2>/dev/null
    if [ ! -s "$MODPATH/custom.pif.prop" ]; then
        [ -n "$_bak_pif" ] && mv -f "$_bak_pif" "$MODPATH/custom.pif.prop" 2>/dev/null
        return 1
    fi
    [ -n "$_bak_pif" ] && rm -f "$_bak_pif" 2>/dev/null
    # Enforce v1.0.2 spoof flags + any user overrides from spoof.conf cleanly.
    engine_enforce_spoof
    return 0
}

# engine_is_legacy_pif SRC — 0 (true) when SRC is missing, empty, or holds an
# older Pixel 6a (bluejay) / Pixel 7 (panther) Canary auto-profile before
# Google Pixel Tablet (tangorpro) became the standard fallback baseline.
engine_is_legacy_pif() {
    _lp="$1"
    [ -s "$_lp" ] || return 0
    grep -qE '^FINGERPRINT=google/(bluejay|panther)_beta/.*:CANARY/' "$_lp" 2>/dev/null && return 0
    grep -q '^DEVICE=bluejay' "$_lp" 2>/dev/null && return 0
    return 1
}

# engine_sync_pif_state SRC [SOURCE_LABEL] — sync nobi/state display fields
# (pif_model, pif_name) from SRC so UI/Action never retain stale model names.
engine_sync_pif_state() {
    _sp="$1"
    _src_lbl="${2:-}"
    [ -s "$_sp" ] || return 1
    _mdl=$(grep -m1 '^MODEL=' "$_sp" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
    _dev=$(grep -m1 '^DEVICE=' "$_sp" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
    [ -n "$_mdl" ] || return 0
    _lbl="${_mdl}${_dev:+ ($_dev)}"
    _full="${_src_lbl:+${_lbl} · ${_src_lbl}}"
    _full="${_full:-$_lbl}"
    if command -v st_set_multi >/dev/null 2>&1; then
        st_set_multi pif_model "$_mdl" pif_name "$_full"
    elif [ -f "$MODPATH/as_store.sh" ]; then
        MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" AS_CFG_ROOT="$CONFIG_DIR" \
            sh "$MODPATH/as_store.sh" state-set-multi pif_model "$_mdl" pif_name "$_full" >/dev/null 2>&1 || :
    fi
    return 0
}

# engine_autopif — upstream's own fetcher; the fallback when our native crawl
# fails. Leaves the engine's prop file in place. 0 on success.
engine_autopif() {
    [ -f "$MODPATH/autopif4.sh" ] || return 1
    sh "$MODPATH/autopif4.sh" -s -m || return 1
    [ -s "$MODPATH/custom.pif.prop" ] || return 1
    engine_enforce_spoof
    return 0
}

# Apply the STRONG flags to every prop file this engine may read.
engine_enforce_spoof() {
    # engine_spoof_kv is deterministic (it reads the real sdk + spoof.conf, never
    # the target file), so compute it ONCE, not once per target file.
    _kvs=$(engine_spoof_kv)
    [ -n "$_kvs" ] || return 0
    _safe_kvs=""
    for _kv in $_kvs; do
        _ek=${_kv%%=*}; _ev=${_kv#*=}
        case "$_ek" in ''|*[!A-Za-z0-9_]*) continue ;; esac
        case "$_ev" in ''|*[!0-9]*) continue ;; esac
        _safe_kvs="${_safe_kvs:+$_safe_kvs }${_ek}=${_ev}"
    done
    [ -n "$_safe_kvs" ] || return 0
    for _f in $(engine_pif_targets); do
        [ -f "$_f" ] || continue
        _tf="${_f}.tmp.$$"
        ENG_KVS="$_safe_kvs" awk '
            BEGIN {
                n = split(ENVIRON["ENG_KVS"], a, " ")
                for (i = 1; i <= n; i++) {
                    eq = index(a[i], "=")
                    if (eq > 0) {
                        k = substr(a[i], 1, eq - 1)
                        K[i] = k; V[k] = substr(a[i], eq + 1); SEEN[k] = 0
                    }
                }
            }
            {
                eq = index($0, "=")
                if (eq > 0) {
                    k = substr($0, 1, eq - 1)
                    if (k in V) {
                        print k "=" V[k]
                        SEEN[k] = 1
                        next
                    }
                }
                print
            }
            END {
                for (i = 1; i <= n; i++) {
                    k = K[i]
                    if (k != "" && !SEEN[k]) print k "=" V[k]
                }
            }
        ' "$_f" > "$_tf" 2>/dev/null && mv -f "$_tf" "$_f" 2>/dev/null || rm -f "$_tf" 2>/dev/null
    done
}

# Seconds before the native crawl / upstream fetcher are killed. Generous on
# purpose: both fetchers time out on their own when nothing arrives (idle
# timeouts / a no-progress watchdog), so these only backstop a stuck process —
# a slow 2G link that is still delivering bytes must not be cut off here.
ENGINE_NATIVE_TIMEOUT=240
ENGINE_AUTOPIF_TIMEOUT=180
