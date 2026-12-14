# shellcheck disable=SC2034
SKIPUNZIP=1
MIN_SDK=29
CONFIG_DIR=/data/adb/tricky_store

if [ "$BOOTMODE" != true ]; then
  abort "install from a root manager, not recovery"
fi
if [ "$KSU" = true ]; then
  case "${KSU_VER_CODE:-}" in
    ''|*[!0-9]*) ;;
    *) [ "$KSU_VER_CODE" -lt 10670 ] && abort "please update KernelSU + manager first" ;;
  esac
fi

case "$ARCH" in
  arm64) ABI_DIR="arm64-v8a" ;;
  arm)   ABI_DIR="armeabi-v7a" ;;
  x64)   ABI_DIR="x86_64" ;;
  x86)   ABI_DIR="x86" ;;
  *)     abort "unsupported arch: $ARCH" ;;
esac

[ "$API" -lt "$MIN_SDK" ] && abort "needs Android 10+ (SDK $MIN_SDK)"

VERSION=$(grep_prop version "${TMPDIR}/module.prop")
NAME=$(grep_prop name "${TMPDIR}/module.prop")

install_file() {
  rm -f "$2/${1##*/}" 2>/dev/null
  unzip -qqjo "$ZIPFILE" "$1" -d "$2" || abort "extract failed: $1"
}

mkdirp() {
  case "$1" in /*) _acc="" ;; *) _acc="." ;; esac
  oIFS="$IFS"; IFS=/
  for _seg in $1; do
    [ -n "$_seg" ] || continue
    _acc="$_acc/$_seg"
    [ -d "$_acc" ] || mkdir "$_acc" 2>/dev/null
  done
  IFS="$oIFS"
  [ -d "$1" ]
}

# ── Device & Environment Telemetry ───────────────────────
_MAN=$(getprop ro.product.manufacturer 2>/dev/null || echo "Unknown")
_MDL=$(getprop ro.product.model 2>/dev/null || echo "Device")
_DEV_LBL="$_MAN $_MDL"
if [ -n "$_MAN" ] && [ -n "$_MDL" ]; then
  _man_lc=$(printf '%s' "$_MAN" | tr 'A-Z' 'a-z')
  _mdl_lc=$(printf '%s' "$_MDL" | tr 'A-Z' 'a-z')
  case "$_mdl_lc" in
    "$_man_lc"*) _DEV_LBL="$_MDL" ;;
  esac
  unset _man_lc _mdl_lc
fi
_REL=$(getprop ro.build.version.release 2>/dev/null || echo "$API")

_ROOT="Magisk"
if [ "$KSU" = "true" ]; then
  _ROOT="KernelSU (${KSU_VER:-$KSU_VER_CODE})"
elif [ "$APATCH" = "true" ]; then
  _ROOT="APatch (${APATCH_VER:-$APATCH_VER_CODE})"
elif [ -n "$MAGISK_VER" ]; then
  _ROOT="Magisk (${MAGISK_VER})"
fi

# ── Modern Minimalist Installation UI ─────────────────────
ui_print " "
ui_print "╭── NOBI INTEGRITY FIX · ${VERSION:-v1.0.4} ────────"
ui_print "│  Hardware Keystore & Strong Play Shield"
ui_print "│  Author   : NavajyotiBayan"
ui_print "╰─────────────────────────────────────"
ui_print " "
ui_print "╭── SYSTEM SPECIFICATIONS ────────────"
ui_print "│  Device   : $_DEV_LBL"
ui_print "│  Android  : $_REL (API $API)"
ui_print "│  Platform : $ARCH ($ABI_DIR)"
ui_print "│  Manager  : $_ROOT"
ui_print "╰─────────────────────────────────────"
ui_print " "

# Terminate running background daemons from old installs
for proc in TEESimulator supervisor daemon ta-enhanced TrickyStoreOSS aswatcher; do
  for pid in $(pidof "$proc" 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
done

# ── Phase 1/4: Environment & Conflict Check ───────────────
ui_print "╭── [1/4] CONFLICT SCANNER ───────────"

CONFLICT_LIST="tricky_store_v2 TrickyStore \
  tee_simulator TEESimulator TEESimulator-RS teesim \
  safetynet-fix Universal_SafetyNet_Fix \
  MagiskHidePropsConf \
  TA_utl tricky_addon TA_enhanced tsupport-advance \
  Yurikey specter"
case "$NAME" in
  *"[Lite]"*) ;;
  *) CONFLICT_LIST="$CONFLICT_LIST playintegrityfix playintegrityfork play_integrity_fix playcurl playcurlNEXT pif_strong pif_force" ;;
esac

CONFLICTS=0
for c in $CONFLICT_LIST ; do
  cp_dir="/data/adb/modules/$c"
  if [ -d "$cp_dir" ] && [ "$(basename "$cp_dir")" != "$(basename "$MODPATH")" ]; then
    CONFLICTS=$((CONFLICTS+1))
    touch "$cp_dir/disable" 2>/dev/null
  fi
  [ -d "/data/adb/modules_update/$c" ] && rm -rf "/data/adb/modules_update/$c" 2>/dev/null
done

_ib=/data/adb/modules/playintegrityfix
if [ -d "$_ib" ] && [ "$(basename "$_ib")" != "$(basename "$MODPATH")" ] \
   && grep -qiE 'MeowDump|webuiIcon|ntegrity.?[Bb]ox' "$_ib/module.prop" 2>/dev/null; then
  CONFLICTS=$((CONFLICTS+1))
  touch "$_ib/disable" 2>/dev/null
fi

if [ $CONFLICTS -eq 0 ]; then
  ui_print "│  ✔ No conflicting modules detected"
else
  ui_print "│  ✔ Cleaned $CONFLICTS conflicting module(s)"
fi
ui_print "╰─────────────────────────────────────"
ui_print " "

# ── Phase 2/4: Deploying Attestation Components ───────────
ui_print "╭── [2/4] DEPLOYING ENGINES ──────────"

install_file "engine.sh" "$MODPATH"
# shellcheck source=/dev/null
. "$MODPATH/engine.sh"

for f in module.prop service.sh post-fs-data.sh action.sh \
         uninstall.sh common_func.sh as_store.sh boot_guard.sh sepolicy.rule \
         keybox_fetch.sh keybox_crl.sh doctor.sh doctor_fix.sh aswatcher.sh backup_ctl.sh vbmeta_digest.sh clean_gms.sh launch_checker.sh profile_ctl.sh target_ctl.sh build_target_txt.sh status_fetch.sh description.txt \
         rom_spoof_block.sh conflict_scan.sh sync_patch.sh patch_resolve.sh beta_pif.sh \
         denylist.sh \
         pif_native_fetch.sh logcat_cleanup.sh collect_logs.sh \
         import_pif.sh reapply_spoof.sh reset_defaults.sh \
         pif_fallback_1.prop pif_fallback_2.prop \
         target.txt daemon LICENSE NOTICE \
         $ENGINE_FILES ; do
  install_file "$f" "$MODPATH"
done

chmod 755 "$MODPATH/profile_ctl.sh" 2>/dev/null

if unzip -l "$ZIPFILE" 2>/dev/null | grep -q "^.*banner\.png"; then
  install_file "banner.png" "$MODPATH"
  chmod 644 "$MODPATH/banner.png" 2>/dev/null
fi

# Install attestation engine (TEESimulator-RS / TrickyStoreOSS)
install_file "attest.sh" "$MODPATH"
# shellcheck source=/dev/null
. "$MODPATH/attest.sh"
attest_install

ui_print "│  ✔ Core Keystore interceptor installed"

# Install Zygisk binaries & dex
if [ "$ENGINE" != "none" ]; then
  mkdirp "$MODPATH/zygisk"
  for z in arm64-v8a armeabi-v7a x86 x86_64; do
    if unzip -l "$ZIPFILE" 2>/dev/null | grep -q "zygisk/$z.so"; then
      unzip -qqo "$ZIPFILE" "zygisk/$z.so" -d "$MODPATH" 2>/dev/null
    fi
  done
  install_file "classes.dex" "$MODPATH"

  HAS_ZYGISK_SO=0
  [ -f "$MODPATH/zygisk/$ABI_DIR.so" ] && HAS_ZYGISK_SO=1

  if [ $HAS_ZYGISK_SO -eq 1 ]; then
    ui_print "│  ✔ Zygisk engine loaded ($ABI_DIR)"
  else
    ui_print "│  ▲ No Zygisk binary found for $ABI_DIR"
  fi

  if [ "$KSU" = "true" ] || [ "$APATCH" = "true" ]; then
    _has_zygisk=0
    for _z in zygisksu rezygisk neozygisk zygisk_neo; do
      if [ -d "/data/adb/modules/$_z" ] && [ ! -f "/data/adb/modules/$_z/disable" ]; then
        _has_zygisk=1
        break
      fi
    done
    [ "$_has_zygisk" -eq 0 ] && ui_print "│  ▲ Note: Install Zygisk Next / ReZygisk"
  fi
fi

# Clean up legacy bin/ helpers from prior upgrades and confirm shell watcher is staged
rm -rf "$MODPATH/bin" 2>/dev/null
[ -f "$MODPATH/aswatcher.sh" ] && ui_print "│  ✔ Target & conflict watcher staged"

# Deploy WebUI
mkdirp "$MODPATH/webroot"
if unzip -l "$ZIPFILE" 2>/dev/null | grep -q "webroot/index.html"; then
  unzip -qqo "$ZIPFILE" "webroot/index.html" -d "$MODPATH" || abort "extract failed: webroot/index.html"
  if unzip -l "$ZIPFILE" 2>/dev/null | grep -q "webroot/main.js"; then
    unzip -qqo "$ZIPFILE" "webroot/main.js" -d "$MODPATH" || abort "extract failed: webroot/main.js"
  fi
  chmod 644 "$MODPATH/webroot"/*.html "$MODPATH/webroot"/*.js 2>/dev/null
  ui_print "│  ✔ WebUI staged"
fi
mkdirp "$MODPATH/profiles"
if unzip -l "$ZIPFILE" 2>/dev/null | grep -q "profiles/.*\.pif\.prop"; then
  unzip -qqo "$ZIPFILE" "profiles/*.pif.prop" -d "$MODPATH" 2>/dev/null
  chmod 644 "$MODPATH/profiles"/*.pif.prop 2>/dev/null
  _prof_n=$(ls -1 "$MODPATH/profiles"/*.pif.prop 2>/dev/null | wc -l | tr -d ' ')
  ui_print "│  ✔ Profile Catalog (${_prof_n:-0} Pixel devices) staged"
fi
ui_print "╰─────────────────────────────────────"
ui_print " "

# ── Phase 3/4: Initializing Configuration ─────────────────
ui_print "╭── [3/4] CONFIG & PROFILE CATALOG ───"

mkdirp "$CONFIG_DIR"

if [ -f "$MODPATH/as_store.sh" ]; then
  MODPATH="$MODPATH" sh "$MODPATH/as_store.sh" migrate 2>/dev/null
fi
if [ -f "$MODPATH/boot_guard.sh" ]; then
  MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" sh "$MODPATH/boot_guard.sh" clear >/dev/null 2>&1 || :
fi
ui_print "│  ✔ Root storage: tricky_store/nobi"

# Clean obsolete unused helpers and legacy offline keybox files from prior versions
rm -f "$MODPATH/prop_unify.sh" "$MODPATH/keybox_info.sh" "$MODPATH/keybox.xml" "$MODPATH/restore_keybox.sh" 2>/dev/null

# Restore or initialize PIF (Default Pixel Tablet tangorpro baseline)
_custom_pif_ok=0
_pif_migrated=""
if [ -f "$MODPATH/as_store.sh" ]; then
  _pif_migrated=$(MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" AS_CFG_ROOT="$CONFIG_DIR" sh "$MODPATH/as_store.sh" state-get pif_migrated_tablet 2>/dev/null)
fi
if [ -s "$CONFIG_DIR/custom.pif.prop" ] && \
   grep -q '^custom_pif=1' "$CONFIG_DIR/nobi/config" 2>/dev/null; then
  if [ "$_pif_migrated" != "1" ] && \
     grep -qE '^FINGERPRINT=google/(bluejay|panther)_beta/.*:CANARY/' "$CONFIG_DIR/custom.pif.prop" 2>/dev/null; then
    # One-time upgrade of deprecated v1.0.0/v1.0.1 Canary lock to Google Pixel Tablet baseline;
    # subsequent manual selections via WebUI keep pif_migrated_tablet=1 and remain untouched.
    rm -f "$CONFIG_DIR/custom.pif.prop" 2>/dev/null
    [ -f "$MODPATH/as_store.sh" ] && \
      MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" AS_CFG_ROOT="$CONFIG_DIR" sh "$MODPATH/as_store.sh" set custom_pif 0 >/dev/null 2>&1 || :
  elif engine_install_pif "$CONFIG_DIR/custom.pif.prop" 2>/dev/null; then
    _custom_pif_ok=1
    if [ -f "$MODPATH/as_store.sh" ]; then
      _st_mdl=$(MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" AS_CFG_ROOT="$CONFIG_DIR" sh "$MODPATH/as_store.sh" state-get pif_model 2>/dev/null)
      [ -z "$_st_mdl" ] && { engine_sync_pif_state "$CONFIG_DIR/custom.pif.prop" >/dev/null 2>&1 || : ; }
    fi
    ui_print "│  ✔ Custom profile restored"
  fi
fi
if [ "$_custom_pif_ok" = "0" ]; then
  if engine_is_legacy_pif "$CONFIG_DIR/pif.prop" || \
     ! grep -q '^DEVICE=tangorpro' "$CONFIG_DIR/pif.prop" 2>/dev/null; then
    cp -f "$MODPATH/pif_fallback_1.prop" "$CONFIG_DIR/pif.prop" 2>/dev/null
    engine_install_pif "$MODPATH/pif_fallback_1.prop" 2>/dev/null || :
    engine_sync_pif_state "$MODPATH/pif_fallback_1.prop" >/dev/null 2>&1 || :
    ui_print "│  ✔ Profile : Pixel Tablet (tangorpro)"
  else
    engine_install_pif "$CONFIG_DIR/pif.prop" 2>/dev/null || :
    engine_sync_pif_state "$CONFIG_DIR/pif.prop" >/dev/null 2>&1 || :
    ui_print "│  ✔ Profile : Retained active identity"
  fi
fi
[ -f "$MODPATH/as_store.sh" ] && \
  MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" AS_CFG_ROOT="$CONFIG_DIR" sh "$MODPATH/as_store.sh" state-set pif_migrated_tablet 1 >/dev/null 2>&1 || :
[ -f "$MODPATH/sync_patch.sh" ] && \
  MODPATH="$MODPATH" CONFIG_DIR="$CONFIG_DIR" AS_CFG_ROOT="$CONFIG_DIR" sh "$MODPATH/sync_patch.sh" >/dev/null 2>&1 || :

# Keybox configuration (online sync only — no stale offline keybox shipped)
if [ -s "$CONFIG_DIR/keybox.xml" ]; then
  ui_print "│  ✔ Keybox  : Preserved ($(wc -c < "$CONFIG_DIR/keybox.xml" 2>/dev/null) bytes)"
else
  ui_print "│  ✔ Keybox  : Pending first-boot remote sync"
fi
if grep -q '^custom_keybox=1' "$CONFIG_DIR/nobi/config" 2>/dev/null; then
  ui_print "│  ✔ Source  : Local Custom Keybox (.xml locked)"
else
  ui_print "│  ✔ Source  : Nobi Cloud Shield (24h Auto-Sync)"
fi
ui_print "│  ✔ AutoSync: 24h background refresh"

# Target list - preserve existing user target.txt on updates, seed only if absent
if [ ! -s "$CONFIG_DIR/target.txt" ]; then
  install_file "target.txt" "$CONFIG_DIR"
  ui_print "│  ✔ Targets : Core GMS safe set active"
else
  ui_print "│  ✔ Targets : Preserved existing configuration"
fi
chmod 644 "$CONFIG_DIR/target.txt" 2>/dev/null
ui_print "╰─────────────────────────────────────"
ui_print " "

# ── Phase 4/4: Security Permissions & Finalizing ──────────
ui_print "╭── [4/4] SECURITY & PERMISSIONS ─────"

if [ ! -f "$CONFIG_DIR/hbk" ]; then
  head -c 32 /dev/urandom > "$CONFIG_DIR/hbk"
  chmod 600 "$CONFIG_DIR/hbk"
  ui_print "│  ✔ Hardware Key (HBK) generated"
else
  ui_print "│  ✔ Hardware Key (HBK) verified"
fi

chmod 755 "$MODPATH/daemon" "$MODPATH/supervisor" "$MODPATH/inject" \
          "$MODPATH"/*.sh 2>/dev/null
rm -f "$CONFIG_DIR/tee_status.txt" "$CONFIG_DIR/tee_status" 2>/dev/null
sh "$MODPATH/status_fetch.sh" auto 2>/dev/null || true

ui_print "│  ✔ Execution permissions set (0755)"
ui_print "╰─────────────────────────────────────"
ui_print " "

# ── Completion Banner ─────────────────────────────────────
ui_print "╭── INSTALLATION COMPLETED! ──────────"
ui_print "│  • Reboot device to start driver"
ui_print "│  • Tap module card to open WebUI"
ui_print "│  • Pixel 6–11 Profile Catalog ready"
ui_print "│  • Enjoy STRONG Play Integrity!"
ui_print "╰─────────────────────────────────────"
ui_print " "
