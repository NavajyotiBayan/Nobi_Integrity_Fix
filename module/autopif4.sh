#!/system/bin/sh

if [ "$USER" != "root" -a "$(whoami 2>/dev/null)" != "root" ]; then
  echo "autopif4: need root permissions"; exit 1;
fi;
case "$HOME" in
  *termux*) echo "autopif4: need su root environment"; exit 1;;
esac;

until [ -z "$1" ]; do
  case "$1" in
    -h|--help|help) echo "sh autopif4.sh [-a|-s] [-m]"; exit 0;;
    -a|--advanced|advanced) ARGS="-a"; shift;;
    -s|--strong|strong) FORCE_STRONG=1; shift;;
    -m|--match|match) FORCE_MATCH=1; shift;;
    *) break;;
  esac;
done;

echo "Pixel Canary pif.prop generator script \
  \n  by osm0sis @ xda-developers";

case "$0" in
  *.sh) DIR="$0";;
  *) DIR="$(lsof -p $$ 2>/dev/null | grep -o '/.*autopif4.sh$')";;
esac;
DIR=$(dirname "$(readlink -f "$DIR")");

item() { printf '\n- %s\n' "$*"; }
die() { printf '\nError: %s!\n' "$*"; exit 1; }
die_bb() { die "$*, install busybox"; }
warn() { printf '\nWarning: %s!\n' "$*"; }

find_busybox() {
  [ -n "$BUSYBOX" ] && return 0;
  local path;
  for path in /data/adb/modules/busybox-ndk/system/*/busybox /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
    if [ -f "$path" ]; then
      BUSYBOX="$path";
      return 0;
    fi;
  done;
  return 1;
}

if ! command -v wget >/dev/null 2>&1 || grep -q "wget-curl" "$(command -v wget)" 2>/dev/null; then
  if ! find_busybox; then
    die_bb "wget not found";
  elif $BUSYBOX ping -c1 -s2 android.com 2>&1 | grep -q "bad address"; then
    die_bb "wget broken";
  else
    wget() { $BUSYBOX wget "$@"; }
  fi;
fi;

if date -D '%s' -d "$(date '+%s')" 2>&1 | grep -qE "bad date|invalid option"; then
  if ! find_busybox; then
    die_bb "date broken";
  else
    date() { $BUSYBOX date "$@"; }
  fi;
fi;

if ! echo "A\nB" | grep -m1 -A1 "A" | grep -q "B"; then
  if ! find_busybox; then
    die_bb "grep broken";
  else
    grep() { $BUSYBOX grep "$@"; }
  fi;
fi;

if [ "$DIR" = /data/adb/modules/tricky_store ]; then
  DIR=$DIR/autopif4;
  mkdir -p $DIR;
fi;
cd "$DIR" || die "Cannot enter $DIR";

item "Crawling Android Developers for latest Pixel Beta device list ...";
wget -q -T 10 -O PIXEL_VERSIONS_HTML "https://developer.android.com/about/versions" 2>&1 || exit 1;
LATEST_BETA=$(grep -B4 -A2 'data-icon="preview' PIXEL_VERSIONS_HTML | grep -o 'href="/about/versions/.*[0-9]"' | cut -d\" -f2);
[ "$LATEST_BETA" ] || LATEST_BETA=$(grep -oE 'href="/about/versions/[0-9]{2}"' PIXEL_VERSIONS_HTML | cut -d\" -f2 | sort -ru | head -n1);
wget -q -T 10 -O PIXEL_LATEST_HTML "https://developer.android.com$LATEST_BETA" 2>&1 || exit 1;
wget -q -T 10 -O PIXEL_FI_HTML "https://developer.android.com$(grep -o 'href=".*download.*"' PIXEL_LATEST_HTML | grep -v 'ota' | cut -d\" -f2 | sort -ru | head -n1)" 2>&1 || exit 1;
wget -q -T 10 -O PIXEL_OTA_HTML "https://developer.android.com$(grep -o 'href=".*download-ota.*"' PIXEL_LATEST_HTML | cut -d\" -f2 | sort -ru | head -n1)" 2>&1 || exit 1;
SRC=FI; [ "$(grep 'tr id=' PIXEL_FI_HTML | sed 's;.*<tr id="\(.*\)">.*;\1;' | wc -w)" -lt "$(grep 'tr id=' PIXEL_OTA_HTML | sed 's;.*<tr id="\(.*\)">.*;\1;' | wc -w)" ] && SRC=OTA;
MODEL_LIST="$(grep -A1 'tr id=' PIXEL_${SRC}_HTML | grep 'td' | sed 's;.*<td>\(.*\)</td>.*;\1;')";
PRODUCT_LIST="$(grep 'tr id=' PIXEL_${SRC}_HTML | sed 's;.*<tr id="\(.*\)">.*;\1_beta;')";
echo "$PRODUCT_LIST" | wc -w;

item "Selecting Pixel Beta device ...";
if [ "$FORCE_MATCH" ]; then
  DEVICE="$(getprop ro.product.device)";
  case "$(echo ' '$PRODUCT_LIST' ')" in
    *" ${DEVICE}_beta "*)
      MODEL="$(getprop ro.product.model)";
      PRODUCT="${DEVICE}_beta";
    ;;
  esac;
fi;
_pick_line() {
  printf '%s\n' "$1" | sed -n "${2}p";
}
set_random_beta() {
  list_count="$(printf '%s\n' "$MODEL_LIST" | awk 'END{print NR}')";
  [ "${list_count:-0}" -gt 0 ] || die "No Pixel Beta devices found";
  _seed="$(date +%s 2>/dev/null || echo 1)$$";
  case "$_seed" in ''|*[!0-9]*) _seed=1 ;; esac;
  list_rand="$(( (_seed % list_count) + 1 ))";
  MODEL="$(_pick_line "$MODEL_LIST" "$list_rand")";
  PRODUCT="$(_pick_line "$PRODUCT_LIST" "$list_rand")";
  DEVICE="$(printf '%s' "$PRODUCT" | sed 's/_beta//')";
}
if [ -z "$PRODUCT" ]; then
  set_random_beta;
fi;
echo "$MODEL ($PRODUCT)";

get_canary_info() {
  item "Crawling Android Flash Tool for latest Pixel Canary build info ...";
  wget -q -T 10 -O PIXEL_FLASH_HTML "https://flash.android.com/" 2>&1 || exit 1;
  wget -q -T 10 -O PIXEL_STATION_JSON --header "Referer: https://flash.android.com" "https://content-flashstation-pa.googleapis.com/v1/builds?product=$PRODUCT&key=$(grep -o '<body data-client-config=.*' PIXEL_FLASH_HTML | cut -d\; -f2 | cut -d\& -f1)" 2>&1 || exit 1;
  if command -v tac >/dev/null 2>&1; then
    tac PIXEL_STATION_JSON | grep -m1 -A13 '"canary": true' > PIXEL_CANARY_JSON;
  else
    awk '{a[NR]=$0} END{for(i=NR;i>=1;i--) print a[i]}' PIXEL_STATION_JSON | grep -m1 -A13 '"canary": true' > PIXEL_CANARY_JSON;
  fi;
  ID="$(grep 'releaseCandidateName' PIXEL_CANARY_JSON | cut -d\" -f4)";
  INCREMENTAL="$(grep 'buildId' PIXEL_CANARY_JSON | cut -d\" -f4)";
}
get_canary_info;
if [ -z "$ID" -o -z "$INCREMENTAL" ] && [ "$FORCE_MATCH" ]; then
  warn "Failed to extract matching build info from JSON";
  item "Retrying with random Pixel Beta device ...";
  set_random_beta;
  echo "$MODEL ($PRODUCT)";
  get_canary_info;
fi;
[ -z "$ID" -o -z "$INCREMENTAL" ] && die "Failed to extract build info from JSON";
echo "Android $(grep 'releaseTrackVersionName' PIXEL_CANARY_JSON | cut -d\" -f4)";

FI="$(grep 'factoryImageDownloadUrl' PIXEL_CANARY_JSON | cut -d\" -f4)";
case "$FI" in
  https://*[!A-Za-z0-9_.:/\-?\&=%+]*) warn "Invalid Factory Image URL skipped"; FI="" ;;
  https://*) ;;
  *) warn "Non-HTTPS or missing Factory Image URL skipped"; FI="" ;;
esac;
if [ -n "$FI" ]; then
  wget -q -T 10 -S --spider -o PIXEL_ZIP_HEADERS "$FI" 2>&1;
fi;
if [ -f PIXEL_ZIP_HEADERS ] && grep -q 'Last-Modified' PIXEL_ZIP_HEADERS; then
  CANARY_REL_DATE="$(date -D '%a, %d %b %Y %H:%M:%S %Z' -d "$(grep -o 'Last-Modified.*' PIXEL_ZIP_HEADERS | cut -d\  -f2-)" '+%Y-%m-%d')";
  CANARY_EXP_DATE="$(date -D '%s' -d "$(($(date -D '%Y-%m-%d' -d "$CANARY_REL_DATE" '+%s') + 60 * 60 * 24 * 7 * 6))" '+%Y-%m-%d')";
  printf 'Canary Released: %s\nEstimated Expiry: %s\n' "$CANARY_REL_DATE" "$CANARY_EXP_DATE";
else
  warn "Failed to determine Release Date from HTTP headers";
  CANARY_REL_DATE="Unknown";
  CANARY_EXP_DATE="Unknown";
fi;

item "Crawling Pixel Update Bulletins for corresponding security patch level ...";
CANARY_ID="$(grep '"id"' PIXEL_CANARY_JSON | sed -e 's;.*canary-\(.*\)".*;\1;' -e 's;^\(.\{4\}\);\1-;')";
[ -z "$CANARY_ID" ] && die "Failed to extract build info from JSON";
wget -q -T 10 -O PIXEL_SECBULL_HTML "https://source.android.com/docs/security/bulletin/pixel" 2>&1 || exit 1;
SECURITY_PATCH="$(grep "<td>$CANARY_ID" PIXEL_SECBULL_HTML | sed 's;.*<td>\(.*\)</td>;\1;')";
if [ -z "$SECURITY_PATCH" ]; then
  warn "Failed to determine exact security patch level from Pixel Update Bulletins";
  item "Assuming probable security patch level from Canary build info ...";
  SECURITY_PATCH="${CANARY_ID}-05";
fi;
echo "$SECURITY_PATCH";

item "Adding corresponding first API level ...";
case $DEVICE in
  bluejay) DEVICE_INITIAL_SDK_INT=32;; # Pixel 6a
  panther|cheetah) DEVICE_INITIAL_SDK_INT=33;; # Pixel 7 Series
  lynx) DEVICE_INITIAL_SDK_INT=33;; # Pixel 7a
  felix) DEVICE_INITIAL_SDK_INT=33;; # Pixel Fold
  tangorpro) DEVICE_INITIAL_SDK_INT=33;; # Pixel Tablet
  shiba|husky) DEVICE_INITIAL_SDK_INT=34;; # Pixel 8 Series
  akita) DEVICE_INITIAL_SDK_INT=34;; # Pixel 8a
  tokay|caiman|komodo|comet) DEVICE_INITIAL_SDK_INT=34;; # Pixel 9 Series
  tegu) DEVICE_INITIAL_SDK_INT=35;; # Pixel 9a
  frankel|blazer|mustang|rango) DEVICE_INITIAL_SDK_INT=36;; # Pixel 10 Series
  stallion) DEVICE_INITIAL_SDK_INT=35;; # Pixel 10a; Actual 36
  cubs|grizzly|kodiak|yogi) DEVICE_INITIAL_SDK_INT=37;; # Pixel 11 Series
  *) DEVICE_INITIAL_SDK_INT=37;;
esac;
echo "$DEVICE_INITIAL_SDK_INT";
[ "$DEVICE_INITIAL_SDK_INT" -gt 35 ] && warn "First API level 36 and greater may require an RKP keybox to pass";

item "Dumping values to minimal pif.prop ...";
cat <<EOF | tee pif.prop;
MANUFACTURER=Google
MODEL=$MODEL
FINGERPRINT=google/$PRODUCT/$DEVICE:CANARY/$ID/$INCREMENTAL:user/release-keys
PRODUCT=$PRODUCT
DEVICE=$DEVICE
SECURITY_PATCH=$SECURITY_PATCH
DEVICE_INITIAL_SDK_INT=$DEVICE_INITIAL_SDK_INT
EOF

for MIGRATE in migrate.sh /data/adb/modules/tricky_store/migrate.sh; do
  [ -f "$MIGRATE" ] && break; 
done;
if [ -f "$MIGRATE" ]; then
  for OLDPIF in /data/adb/modules/tricky_store/custom.pif.prop /data/adb/modules/tricky_store/custom.pif.json; do
    [ -f "$OLDPIF" ] && break;
  done;
  if [ -f "$OLDPIF" ]; then
    grep -qE '(//|#).*security_patch' "$OLDPIF" && PATCH_COMMENT=1;
    grep -qE "verboseLogs|VERBOSE_LOGS" "$OLDPIF" && ARGS="-a";
  else
    FORCE_STRONG=1;
  fi;
  if [ "$FORCE_STRONG" ]; then
    item "Forcing configuration for <A13 PI Strong ...";
    ARGS="-a"; PATCH_COMMENT=1; spoofProvider=0;
  else
    item "Retaining existing configuration ...";
  fi;
  [ -d /data/adb/tricky_store -o -d /data/adb/teesim -o -d /data/adb/omk ] && unset PATCH_COMMENT;
  item "Converting pif.prop to custom.pif.prop with migrate.sh:";
  rm -f pif.json custom.pif.json custom.pif.prop;
  sh "$MIGRATE" -i $ARGS pif.prop;
  _get_adv() {
    case "$1" in
      spoofBuild) printf '%s' "$spoofBuild" ;;
      spoofProps) printf '%s' "$spoofProps" ;;
      spoofProvider) printf '%s' "$spoofProvider" ;;
      spoofSignature) printf '%s' "$spoofSignature" ;;
      spoofVendingFinger) printf '%s' "$spoofVendingFinger" ;;
      spoofVendingSdk) printf '%s' "$spoofVendingSdk" ;;
      verboseLogs) printf '%s' "$verboseLogs" ;;
    esac
  }
  _set_adv() {
    case "$2" in ''|*[!0-9]*) return 1 ;; esac
    case "$1" in
      spoofBuild) spoofBuild="$2" ;;
      spoofProps) spoofProps="$2" ;;
      spoofProvider) spoofProvider="$2" ;;
      spoofSignature) spoofSignature="$2" ;;
      spoofVendingFinger) spoofVendingFinger="$2" ;;
      spoofVendingSdk) spoofVendingSdk="$2" ;;
      verboseLogs) verboseLogs="$2" ;;
    esac
  }
  if [ -n "$ARGS" ]; then
    grep_config() {
      if [ -f "$2" ]; then
        case "$2" in
          *.json) grep -m1 "\"$1\"" "$2" | cut -d\" -f4;;
          *.prop) grep -m1 "^$1=" "$2" | cut -d= -f2- | cut -d\# -f1 | sed 's/[[:space:]]*$//';;
        esac;
      fi;
    }
    _vl=$(grep_config "VERBOSE_LOGS" "$OLDPIF");
    _set_adv verboseLogs "$_vl" 2>/dev/null || :;
    ADVSETTINGS="spoofBuild spoofProps spoofProvider spoofSignature spoofVendingFinger spoofVendingSdk verboseLogs";
    for SETTING in $ADVSETTINGS; do
      if [ -z "$(_get_adv "$SETTING")" ]; then
        _set_adv "$SETTING" "$(grep_config "$SETTING" "$OLDPIF")" 2>/dev/null || :;
      fi;
      TMPVAL="$(_get_adv "$SETTING")";
      case "$TMPVAL" in
        ''|*[!0-9]*) ;;
        *) sed -i "s;^\($SETTING=\).*;\1$TMPVAL;" custom.pif.prop ;;
      esac;
    done;
  fi;
  [ "$PATCH_COMMENT" ] && sed -i 's;ro.build.version.security_patch;#ro.build.version.security_patch;' custom.pif.prop;
  printf '\n# Canary Released: %s\n# Estimated Expiry: %s\n' "$CANARY_REL_DATE" "$CANARY_EXP_DATE" >> custom.pif.prop;
  cat custom.pif.prop;
fi;

if [ "$DIR" = /data/adb/modules/tricky_store/autopif4 ]; then
  if [ -f /data/adb/modules/tricky_store/migrate.sh ]; then
    NEWNAME="custom.pif.prop";
  else
    NEWNAME="pif.prop";
  fi;
  for OLDPIF in $NEWNAME custom.pif.json; do
    if [ -f "../$OLDPIF" ]; then
      item "Renaming old file to $OLDPIF.bak ...";
      mv -fv ../$OLDPIF ../$OLDPIF.bak;
    fi;
  done;
  item "Installing new prop ...";
  cp -fv $NEWNAME ..;
  TS_DIR=/data/adb/tricky_store;
  if [ -d /data/adb/teesim -o -d /data/adb/omk ]; then
    warn "TEESimulator v4.x/Oh My KeyMint must be configured manually, ensure patch levels match ro.build.version.security_patch value";
  elif [ -d "$TS_DIR" ]; then
    TS_SECPAT=$TS_DIR/security_patch.txt;
    touch $TS_SECPAT;
    if [ -f /data/adb/modules/tricky_store/libTEESimulator.so -o -f /data/adb/modules/tricky_store/libTrickyStoreOSS.so ]; then
      item "Updating TEESimulator/Tricky Store OSS security_patch.txt ...";
      if [ ! -s "$TS_SECPAT" ]; then
        cat <<EOF > $TS_SECPAT;
all=

[com.google.android.gms]
system=no
EOF
      fi;
    else
      item "Updating Tricky Store security_patch.txt ...";
      [ -s "$TS_SECPAT" ] || echo "all=" > $TS_SECPAT;
      _sp_nodash=$(printf '%s' "$SECURITY_PATCH" | tr -d '-')
      grep -qE '^[0-9]{8}$' "$TS_SECPAT" && sed -i "s/^[0-9]\{8\}$/$_sp_nodash/" "$TS_SECPAT";
      grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' "$TS_SECPAT" && sed -i "s/^[0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}$/$SECURITY_PATCH/" "$TS_SECPAT";
    fi;
    if ! grep -q 'all=device_default' $TS_SECPAT; then
      grep -q 'all=' $TS_SECPAT && sed -i "s/all=.*/all=$SECURITY_PATCH/" $TS_SECPAT;
    fi;
    if ! grep -q 'system=no' $TS_SECPAT; then
      _sp_ym=$(printf '%s' "$SECURITY_PATCH" | tr -d '-' | cut -c-6)
      grep -q 'system=' $TS_SECPAT && sed -i "s/system=.*/system=$_sp_ym/" $TS_SECPAT;
    fi;
    sed -i '$a\' $TS_SECPAT;
    cat $TS_SECPAT;
  fi;
  if [ -f /data/adb/modules/tricky_store/killpi.sh ]; then
    item "Killing any running GMS DroidGuard/Play Store processes ...";
    sh /data/adb/modules/tricky_store/killpi.sh 2>&1 || true;
  fi;
fi;
