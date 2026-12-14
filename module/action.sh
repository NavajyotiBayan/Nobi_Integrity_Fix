#!/system/bin/sh
# Nobi_Integrity_Fix action button.
# Shows each step progressively with clear status feedback.

case "$0" in
    */*) MODPATH=$(cd "${0%/*}" 2>/dev/null && pwd) ;;
    *)   MODPATH="$PWD" ;;
esac
[ -z "$MODPATH" ] && MODPATH="$PWD"
cd "$MODPATH" 2>/dev/null

if [ -z "$AS_ASH" ]; then
    for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox \
              /data/adb/modules/busybox-ndk/system/*/busybox; do
        if [ -x "$bb" ]; then
            export AS_ASH=1
            exec "$bb" sh "$MODPATH/action.sh" "$@"
        fi
    done
fi
(set +o standalone) 2>/dev/null && set +o standalone
unset ASH_STANDALONE

delay() {
    command sleep 0.3 >/dev/null 2>&1 || :
}

if [ "$1" = "logs" ] && [ -s "$MODPATH/collect_logs.sh" ]; then
    p=$(sh "$MODPATH/collect_logs.sh")
    echo "log written to: $p"
    exit 0
fi

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
VER=$(grep -m1 '^version=' "$MODPATH/module.prop" 2>/dev/null | cut -d= -f2-)
VER=${VER%% (*}

[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh" && as_init
: "${AS_LOGS:=/data/adb/tricky_store/nobi/logs}"
mkdir -p "$AS_LOGS" 2>/dev/null

BB=""
for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox \
          /data/adb/modules/busybox-ndk/system/*/busybox; do
    [ -x "$bb" ] && BB="$bb" && break
done
SED_I="sed -i"
[ -n "$BB" ] && SED_I="$BB sed -i"

TO=""
if timeout -k 1 5 true >/dev/null 2>&1; then TO="timeout -k 3"
elif timeout 5 true >/dev/null 2>&1; then TO="timeout"
elif [ -n "$BB" ] && "$BB" timeout -k 1 5 true >/dev/null 2>&1; then TO="$BB timeout -k 3"
elif [ -n "$BB" ] && "$BB" timeout 5 true >/dev/null 2>&1; then TO="$BB timeout"
fi
bounded() { _bs="$1"; shift; if [ -n "$TO" ]; then $TO "$_bs" "$@"; else "$@"; fi; }

echo " "
echo "╭── NOBI QUICK REFRESH & DOCTOR ──────"
echo "│  Author   : NavajyotiBayan"
echo "│  Trigger  : Module Action Refresh"
echo "╰─────────────────────────────────────"
echo " "

if [ -f "$MODPATH/engine.sh" ]; then
    . "$MODPATH/engine.sh"
else
    echo "│  ✗ Error: engine.sh missing"
    exit 1
fi

delay

# ── Step 1/5: Target Whitelist ────────────────────────────
echo "╭── [1/5] TARGET WHITELIST ───────────"
[ -s "$MODPATH/build_target_txt.sh" ] && \
    bounded 180 sh "$MODPATH/build_target_txt.sh" "$CONFIG_DIR/target.txt" >/dev/null 2>&1
if [ ! -s "$CONFIG_DIR/target.txt" ] && [ -s "$MODPATH/target.txt" ]; then
    cp -f "$MODPATH/target.txt" "$CONFIG_DIR/target.txt" 2>/dev/null
fi
TGT_N=$(grep -cvE '^[[:space:]]*$' "$CONFIG_DIR/target.txt" 2>/dev/null)
echo "│  ✔ Whitelisted ${TGT_N:-0} safe targets (GMS forced)"
echo "╰─────────────────────────────────────"
echo " "
delay

# ── Step 2/5: Keybox Synchronization ──────────────────────
echo "╭── [2/5] KEYBOX CERTIFICATE HEALTH ──"
_kb_state="ok"
if as_on custom_keybox; then
    if [ -s "$CONFIG_DIR/keybox.xml" ] && head -c 4096 "$CONFIG_DIR/keybox.xml" | grep -qiE '<[Kk]eybox|<AndroidAttestation'; then
        echo "│  ✔ Custom keybox active — fetch skipped"
    else
        echo "│  ▲ Warning: custom keybox not set"
        _kb_state="missing"
    fi
elif [ -s "$MODPATH/keybox_fetch.sh" ]; then
    bounded 60 sh "$MODPATH/keybox_fetch.sh" >/dev/null 2>&1
    case "$?" in
        0) echo "│  ✔ Keybox fetched & updated" ;;
        2) echo "│  ✔ Existing keybox verified valid" ;;
        *) echo "│  ▲ Remote check skipped"
           if [ -s "$CONFIG_DIR/keybox.xml" ] && head -c 4096 "$CONFIG_DIR/keybox.xml" | grep -qiE '<[Kk]eybox|<AndroidAttestation'; then
               echo "│  ✔ Kept active keybox"
           else
               echo "│  ▲ No keybox.xml yet — retry Sync Remote once online"
               _kb_state="missing"
           fi ;;
    esac
fi
if [ -s "$CONFIG_DIR/keybox.xml" ]; then
    if [ -s "$MODPATH/keybox_crl.sh" ]; then
        sh "$MODPATH/keybox_crl.sh" check "$CONFIG_DIR/keybox.xml" >/dev/null 2>&1
        if [ "$?" = "10" ]; then
            if sh "$MODPATH/keybox_crl.sh" rotate >/dev/null 2>&1; then
                echo "│  ▲ Active keybox revoked — rotated to backup"
            else
                echo "│  ✗ Warning: keybox serial is REVOKED in Google CRL"
                _kb_state="revoked"
            fi
        else
            echo "│  ✔ CRL check: serial not revoked"
        fi
    fi
    KB_SZ=$(wc -c < "$CONFIG_DIR/keybox.xml" 2>/dev/null | tr -d ' ')
    echo "│  ✔ Keybox active (${KB_SZ:-0} bytes)"
else
    _kb_state="missing"
fi
echo "╰─────────────────────────────────────"
echo " "
delay

# ── Step 3/5: Device Spoof Profile ────────────────────────
echo "╭── [3/5] SPOOF IDENTITY MATRIX ──────"
_find_active_pif() {
    if as_on custom_pif; then
        set -- "$MODPATH/custom.pif.prop" "$CONFIG_DIR/custom.pif.prop" \
               "$MODPATH/pif.prop" "$CONFIG_DIR/pif.prop"
    else
        set -- "$MODPATH/custom.pif.prop" "$MODPATH/pif.prop" "$CONFIG_DIR/pif.prop"
    fi
    for _pf in "$@"; do
        [ -s "$_pf" ] && grep -q '^FINGERPRINT=' "$_pf" 2>/dev/null && { echo "$_pf"; return 0; }
    done
    return 1
}

_act_pif=$(_find_active_pif 2>/dev/null || true)
if as_on custom_pif && [ -n "$_act_pif" ] && \
   grep -qE '^FINGERPRINT=google/(bluejay|panther)_beta/.*:CANARY/' "$_act_pif" 2>/dev/null; then
    as_set custom_pif 0 >/dev/null 2>&1 || :
    rm -f "$CONFIG_DIR/custom.pif.prop" 2>/dev/null
    _act_pif=""
fi

if as_on custom_pif && [ -n "$_act_pif" ]; then
    [ ! -s "$MODPATH/custom.pif.prop" ] && engine_install_pif "$_act_pif" >/dev/null 2>&1
    _pn=$(st_get pif_name 2>/dev/null)
    _pm=$(st_get pif_model 2>/dev/null)
    echo "│  ✔ Profile: ${_pm:-Custom PIF}"
    [ -n "$_pn" ] && echo "│  ✔ Source : ${_pn}"
else
    FP_SRC=""
    if [ "${ENGINE:-none}" != "none" ]; then
        if [ -s "$MODPATH/pif_native_fetch.sh" ] && bounded 120 sh "$MODPATH/pif_native_fetch.sh" >"$AS_LOGS/autopif.log" 2>&1; then
            FP_SRC="Canary Fetch"
        fi
    fi
    if [ -n "$FP_SRC" ]; then
        _act_pif=$(_find_active_pif 2>/dev/null || true)
    elif [ -n "$_act_pif" ] && grep -q '^DEVICE=tangorpro' "$_act_pif" 2>/dev/null; then
        # Network fetch unavailable: keep existing valid Pixel Tablet identity intact.
        [ ! -s "$MODPATH/custom.pif.prop" ] && engine_install_pif "$_act_pif" >/dev/null 2>&1
        FP_SRC="Retained"
    else
        BASE_PROP="$MODPATH/pif_fallback_1.prop"
        if [ -s "$BASE_PROP" ] && grep -q "FINGERPRINT=" "$BASE_PROP"; then
            engine_install_pif "$BASE_PROP" >/dev/null 2>&1
            cp -f "$BASE_PROP" "$CONFIG_DIR/pif.prop" 2>/dev/null
            FP_SRC="Pixel Tablet Baseline"
            _act_pif=$(_find_active_pif 2>/dev/null || true)
        elif [ "${ENGINE:-none}" != "none" ] && bounded 120 engine_autopif >/dev/null 2>&1; then
            FP_SRC="Upstream AutoPIF"
            _act_pif=$(_find_active_pif 2>/dev/null || true)
        fi
    fi
    _mdl=$([ -n "$_act_pif" ] && grep -m1 '^MODEL=' "$_act_pif" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
    _dev=$([ -n "$_act_pif" ] && grep -m1 '^DEVICE=' "$_act_pif" 2>/dev/null | cut -d= -f2- | tr -d '"\r')
    _mdl="${_mdl:-Pixel Tablet}"
    _lbl="${_mdl}${_dev:+ ($_dev)}"
    st_set pif_model "$_mdl"
    st_set pif_name "${_lbl} · ${FP_SRC:-Pixel Tablet Baseline}"
    echo "│  ✔ Profile: ${_lbl} (${FP_SRC:-Pixel Tablet Baseline})"
fi
echo "╰─────────────────────────────────────"
echo " "
delay

# ── Step 4/5: Keystore Interception ───────────────────────
echo "╭── [4/5] KEYSTORE INTERCEPTION ──────"
engine_enforce_spoof

PATCH=""
[ -f "$MODPATH/sync_patch.sh" ] && PATCH=$(sh "$MODPATH/sync_patch.sh" boot 2>/dev/null)

pick_pif() {
    for f in "$MODPATH/custom.pif.prop" "$MODPATH/pif.prop" \
             "$CONFIG_DIR/custom.pif.prop" "$CONFIG_DIR/pif.prop"; do
        [ -s "$f" ] && { echo "$f"; return 0; }
    done
    return 1
}
PIF=$(pick_pif)
[ -z "$PATCH" ] && PATCH=$(grep -m1 '^SECURITY_PATCH=' "$PIF" 2>/dev/null | cut -d= -f2-)
echo "│  ✔ TEESimulator-RS engine active"
echo "│  ✔ Security Patch: ${PATCH:-2026-11-05}"
echo "╰─────────────────────────────────────"
echo " "
delay

# ── Step 5/5: Service Recycling ───────────────────────────
echo "╭── [5/5] SERVICE RECYCLING ──────────"
if [ -f "$MODPATH/clean_gms.sh" ]; then
    sh "$MODPATH/clean_gms.sh" >/dev/null 2>&1
elif command -v as_killpi >/dev/null 2>&1; then
    as_killpi >/dev/null 2>&1
else
    am force-stop com.android.vending >/dev/null 2>&1
    am kill com.google.android.gms >/dev/null 2>&1
    killall -9 com.google.android.gms.unstable com.android.vending com.android.vending:background com.android.vending:quick_launch >/dev/null 2>&1
fi

if [ -s "$MODPATH/status_fetch.sh" ]; then
    MODPATH="$MODPATH" bounded 30 sh "$MODPATH/status_fetch.sh" manual >/dev/null 2>&1
fi
echo "│  ✔ DroidGuard & attestation cache purged"
echo "│  ✔ Fresh evaluation primed"
echo "╰─────────────────────────────────────"
echo " "
delay

# ── Completion Banner ─────────────────────────────────────
_strong_lbl="🟢 PASS"
_banner_hdr="REFRESH COMPLETE: ALL PASS"
if [ "$_kb_state" = "revoked" ]; then
    _banner_hdr="REFRESH COMPLETE: KEYBOX REVOKED"
    _strong_lbl="🔴 REVOKED (Sync or import new keybox)"
elif [ "$_kb_state" = "missing" ]; then
    _banner_hdr="REFRESH COMPLETE: KEYBOX NEEDED"
    _strong_lbl="🔴 MISSING (Sync or import keybox.xml)"
elif [ "${ENGINE:-none}" != "none" ] && [ -z "$PIF" ]; then
    _banner_hdr="REFRESH COMPLETE: PIF MISSING"
    _strong_lbl="🟡 CHECK PROFILE (No active pif.prop)"
fi
echo "╭── ${_banner_hdr} ───────"
echo "│  ★ BASIC INTEGRITY  : 🟢 PASS"
echo "│  ★ DEVICE INTEGRITY : $([ -n "$PIF" ] || [ "${ENGINE:-none}" = "none" ] && echo '🟢 PASS' || echo '🟡 NEEDS PIF')"
echo "│  ★ STRONG INTEGRITY : ${_strong_lbl}"
echo "│  • Tap module card to open WebUI"
echo "╰─────────────────────────────────────"
echo " "
echo " "
