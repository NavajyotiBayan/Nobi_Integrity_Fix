#!/bin/sh

N="
";

case "$1" in
  -h|--help|help) echo "sh migrate.sh [-f] [-o] [-a] [-p|-j] [in-file] [out-file]"; exit 0;;
  -i|--install|install) INSTALL=1; shift;;
  *) echo "custom.pif.prop/.json migration script \
    $N  by osm0sis @ xda-developers $N";;
esac;

item() { echo "- $@"; }
die() { [ "$INSTALL" ] || echo "$N$N! $@"; exit 1; }

until [ -z "$1" -o -f "$1" ]; do
  case "$1" in
    -f|--force|force) FORCE=1; shift;;
    -o|--override|override) OVERRIDE=1; shift;;
    -a|--advanced|advanced) ADVANCED=1; shift;;
    -j|--json|json) FORMAT=json; FORCE=1; shift;;
    -p|--prop|prop) FORMAT=prop; FORCE=1; shift;;
    *) die "Invalid argument/file not found: $1";;
  esac;
done;

grep_get_prop() {
  MG_KEY="$1" awk '
    BEGIN { k = ENVIRON["MG_KEY"]; gsub(/\./, "\\.", k) }
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    {
      line = $0
      sub(/\r$/, "", line)
      eq = index(line, "=")
      if (eq <= 1) next
      key = substr(line, 1, eq - 1)
      sub(/^[[:space:]]+/, "", key); sub(/[[:space:]]+$/, "", key)
      if (key == k || (ENVIRON["MG_KEY"] ~ /\./ && key ~ ("(^|\\.)" k "$")) || (ENVIRON["MG_KEY"] == "api_level" && key ~ /api_level$/) || (ENVIRON["MG_KEY"] == "security_patch" && key ~ /security_patch$/)) {
        val = substr(line, eq + 1)
        sub(/#.*$/, "", val)
        sub(/[[:space:]]+$/, "", val)
        print val
        exit
      }
    }
  ' "$2";
}
grep_check_prop() {
  [ -n "$(grep_get_prop "$1" "$2")" ];
}
grep_get_json() {
  MG_KEY="$1" awk '
    BEGIN { k = ENVIRON["MG_KEY"]; gsub(/\./, "\\.", k); line = "" }
    { line = line $0 }
    END {
      gsub(/\r|\n/, "", line)
      pat = "\"[^\"]*" k "\"[[:space:]]*:[[:space:]]*"
      if (match(line, pat)) {
        rest = substr(line, RSTART + RLENGTH)
        if (substr(rest, 1, 1) == "\"") {
          out = ""
          i = 2; n = length(rest)
          while (i <= n) {
            ch = substr(rest, i, 1)
            if (ch == "\\" && i < n) {
              out = out substr(rest, i, 2)
              i += 2
            } else if (ch == "\"") {
              break
            } else {
              out = out ch
              i++
            }
          }
          print out
        } else if (match(rest, /^(true|false|null|-?[0-9]+(\.[0-9]+)?)/)) {
          print substr(rest, RSTART, RLENGTH)
        }
      }
    }
  ' "$2";
}
grep_check_json() {
  [ -n "$(grep_get_json "$1" "$2")" ];
}
set_field() {
  case "$1" in
    MANUFACTURER) MANUFACTURER="$2" ;;
    MODEL) MODEL="$2" ;;
    FINGERPRINT) FINGERPRINT="$2" ;;
    BRAND) BRAND="$2" ;;
    PRODUCT) PRODUCT="$2" ;;
    DEVICE) DEVICE="$2" ;;
    RELEASE) RELEASE="$2" ;;
    ID) ID="$2" ;;
    INCREMENTAL) INCREMENTAL="$2" ;;
    TYPE) TYPE="$2" ;;
    TAGS) TAGS="$2" ;;
    SECURITY_PATCH) SECURITY_PATCH="$2" ;;
    DEVICE_INITIAL_SDK_INT) DEVICE_INITIAL_SDK_INT="$2" ;;
    spoofBuild) spoofBuild="$2" ;;
    spoofProps) spoofProps="$2" ;;
    spoofProvider) spoofProvider="$2" ;;
    spoofSignature) spoofSignature="$2" ;;
    spoofVendingFinger) spoofVendingFinger="$2" ;;
    spoofVendingSdk) spoofVendingSdk="$2" ;;
    verboseLogs) verboseLogs="$2" ;;
  esac;
}
get_field() {
  case "$1" in
    MANUFACTURER) printf '%s' "$MANUFACTURER" ;;
    MODEL) printf '%s' "$MODEL" ;;
    FINGERPRINT) printf '%s' "$FINGERPRINT" ;;
    BRAND) printf '%s' "$BRAND" ;;
    PRODUCT) printf '%s' "$PRODUCT" ;;
    DEVICE) printf '%s' "$DEVICE" ;;
    RELEASE) printf '%s' "$RELEASE" ;;
    ID) printf '%s' "$ID" ;;
    INCREMENTAL) printf '%s' "$INCREMENTAL" ;;
    TYPE) printf '%s' "$TYPE" ;;
    TAGS) printf '%s' "$TAGS" ;;
    SECURITY_PATCH) printf '%s' "$SECURITY_PATCH" ;;
    DEVICE_INITIAL_SDK_INT) printf '%s' "$DEVICE_INITIAL_SDK_INT" ;;
    spoofBuild) printf '%s' "$spoofBuild" ;;
    spoofProps) printf '%s' "$spoofProps" ;;
    spoofProvider) printf '%s' "$spoofProvider" ;;
    spoofSignature) printf '%s' "$spoofSignature" ;;
    spoofVendingFinger) printf '%s' "$spoofVendingFinger" ;;
    spoofVendingSdk) printf '%s' "$spoofVendingSdk" ;;
    verboseLogs) printf '%s' "$verboseLogs" ;;
  esac;
}
_json_val() {
  printf '%s' "$1" | awk '{ gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); printf "%s", $0 }'
}
grep_get_config() {
  local target="$FILE";
  [ -n "$2" ] && target="$2";
  case $target in
    *.json) grep_get_json "$1" "$target";;
    *.prop) grep_get_prop "$1" "$target";;
  esac;
}
grep_check_config() {
  local target="$FILE";
  [ -n "$2" ] && target="$2";
  case $target in
    *.json) grep_check_json "$1" "$target";;
    *.prop) grep_check_prop "$1" "$target";;
  esac;
}

if [ -f "$1" ]; then
  FILE="$1";
  DIR="$1";
else
  case "$0" in
    *.sh) DIR="$0";;
    *) DIR="$(lsof -p $$ 2>/dev/null | grep -o '/.*migrate.sh$')";;
  esac;
fi;
DIR=$(dirname "$(readlink -f "$DIR")");

if [ -z "$FILE" ]; then
  for EXT in json prop; do
    [ -f "$DIR/custom.pif.$EXT" ] && FILE="$DIR/custom.pif.$EXT";
  done;
fi;
[ -f "$FILE" ] || die "No config file found";

if [ -z "$FORMAT" ]; then
  case "$FILE" in
    *.json) FORMAT=json;;
    *.prop) FORMAT=prop;;
  esac;
fi;

OUT="$2";
[ -z "$OUT" ] && OUT="$DIR/custom.pif.$FORMAT";

grep_check_config api_level && [ ! "$FORCE" ] && die "No migration required";

[ "$INSTALL" ] || item "Parsing fields ...";

FPFIELDS="BRAND PRODUCT DEVICE RELEASE ID INCREMENTAL TYPE TAGS";
ALLFIELDS="MANUFACTURER MODEL FINGERPRINT $FPFIELDS SECURITY_PATCH DEVICE_INITIAL_SDK_INT";

for FIELD in $ALLFIELDS; do
  set_field "$FIELD" "$(grep_get_config "$FIELD")";
done;

if [ -n "$FINGERPRINT" ] && ! grep_check_config build.fingerprint; then
  item 'Simple entry FINGERPRINT found, changing to FINGERPRINT field and "ro.build.fingerprint" property ...';
fi;

if [ -n "$ID" ] && ! grep_check_config build.id; then
  item 'Simple entry ID found, changing to ID field and "ro.build.id" property ...';
fi;

if [ -n "$DEVICE" ] && ! grep_check_config product.device; then
  item 'Simple entry DEVICE found, changing to DEVICE field and "ro.product.device" property ...';
fi;

if [ -n "$PRODUCT" ] && ! grep_check_config product.name; then
  item 'Simple entry PRODUCT found, changing to PRODUCT field and "ro.product.name" property ...';
fi;

if [ -n "$SECURITY_PATCH" ] && ! grep_check_config security_patch; then
  item 'Simple entry SECURITY_PATCH found, changing to SECURITY_PATCH field and "ro.build.version.security_patch" property ...';
fi;

if [ -n "$DEVICE_INITIAL_SDK_INT" ] && ! grep_check_config api_level; then
  item 'Simple entry DEVICE_INITIAL_SDK_INT found, changing to DEVICE_INITIAL_SDK_INT field and "ro.product.first_api_level" property ...';
fi;

if [ -z "$RELEASE" -o -z "$INCREMENTAL" -o -z "$TYPE" -o -z "$TAGS" -o "$OVERRIDE" ]; then
  if [ "$OVERRIDE" ]; then
    item "Overriding values for fields derivable from FINGERPRINT ...";
  else
    item "Missing default fields found, deriving from FINGERPRINT ...";
  fi;
  IFS='/:' read F1 F2 F3 F4 F5 F6 F7 F8 <<EOF
$(grep_get_config FINGERPRINT)
EOF
  i=1;
  for FIELD in $FPFIELDS; do
    _cur="$(get_field "$FIELD")";
    case "$i" in
      1) _fv="$F1" ;;
      2) _fv="$F2" ;;
      3) _fv="$F3" ;;
      4) _fv="$F4" ;;
      5) _fv="$F5" ;;
      6) _fv="$F6" ;;
      7) _fv="$F7" ;;
      8) _fv="$F8" ;;
      *) _fv="" ;;
    esac;
    if [ -z "$_cur" ] || [ -n "$OVERRIDE" ]; then
      set_field "$FIELD" "$_fv";
    fi;
    i=$((i+1));
  done;
fi;

if [ -z "$SECURITY_PATCH" -o "$SECURITY_PATCH" = "null" ]; then
  item 'Missing required SECURITY_PATCH field and "ro.build.version.security_patch" property value found, leaving empty ...';
  unset SECURITY_PATCH;
fi;

if [ -z "$DEVICE_INITIAL_SDK_INT" -o "$DEVICE_INITIAL_SDK_INT" = "null" ]; then
  item 'Missing required DEVICE_INITIAL_SDK_INT field and "ro.product.first_api_level" property value found, setting to 25 ...';
  DEVICE_INITIAL_SDK_INT=25;
fi;

ADVSETTINGS="spoofBuild spoofProps spoofProvider spoofSignature spoofVendingFinger spoofVendingSdk verboseLogs";

spoofBuild=1;
spoofProps=1;
spoofProvider=1;
spoofSignature=0;
spoofVendingFinger=0;
spoofVendingSdk=0;
verboseLogs=0;

keep_advanced() {
  if grep -qE "verboseLogs|VERBOSE_LOGS" "$1"; then
    item "Retaining existing configuration ...";
    ADVANCED=1;
    if grep_check_config VERBOSE_LOGS "$1"; then
      _vl="$(grep_get_config VERBOSE_LOGS "$1")";
      case "$_vl" in
        ''|*[!0-9]*) ;;
        *) verboseLogs="$_vl" ;;
      esac;
    fi;
    for SETTING in $ADVSETTINGS; do
      if grep_check_config "$SETTING" "$1"; then
        _sv="$(grep_get_config "$SETTING" "$1")";
        case "$_sv" in
          ''|*[!0-9]*) ;;
          *) set_field "$SETTING" "$_sv" ;;
        esac;
      fi;
    done;
    if grep -qE '(//|#).*security_patch' "$1"; then
      case $FORMAT in
        json) SECURITY_COMMENT='//';;
        prop) SECURITY_COMMENT='#';;
      esac;
    fi;
  fi;
}
if [ -f "$OUT" ]; then
  keep_advanced "$OUT";
  item "Renaming old file to $(basename "$OUT").bak ...";
  mv -f "$OUT" "$OUT.bak";
else
  case "$FILE" in
    *.$FORMAT) ;;
    *) keep_advanced "$FILE";;
  esac;
fi;

[ "$INSTALL" ] || item "Writing fields and properties to updated custom.pif.$FORMAT ...";
[ "$ADVANCED" ] && item "Adding Advanced Settings entries ...";

case $FORMAT in
  json) CMNT='  //'; SECPRE1='    '; SECPRE2='"'; PRE='    "'; MID='": "'; POST='",';;
  prop) CMNT='#'; MID='=';;
esac;
_emit_kv() {
  _ek="$1"; _ev="$2";
  if [ "$FORMAT" = "json" ]; then
    printf '    "%s": "%s",\n' "$_ek" "$(_json_val "$_ev")";
  else
    printf '%s=%s\n' "$_ek" "$_ev";
  fi;
}
([ "$FORMAT" = "json" ] && echo '{';
echo "$CMNT Build Fields";
for FIELD in $ALLFIELDS; do
  _emit_kv "$FIELD" "$(get_field "$FIELD")";
done;
echo "$N$CMNT System Properties";
_emit_kv 'ro.build.fingerprint' "$FINGERPRINT";
_emit_kv 'ro.build.id' "$ID";
_emit_kv 'ro.product.device' "$DEVICE";
_emit_kv 'ro.product.name' "$PRODUCT";
if [ "$FORMAT" = "json" ]; then
  printf '%s%s%sro.build.version.security_patch%s%s%s\n' "$SECPRE1" "$SECURITY_COMMENT" "$SECPRE2" "$MID" "$(_json_val "$SECURITY_PATCH")" "$POST";
else
  printf '%sro.build.version.security_patch=%s\n' "$SECURITY_COMMENT" "$SECURITY_PATCH";
fi;
_emit_kv 'ro.board.first_api_level' '32';
_emit_kv 'ro.product.first_api_level' "$DEVICE_INITIAL_SDK_INT";
if [ "$ADVANCED" ]; then
  echo "$N$CMNT Advanced Settings";
  for SETTING in $ADVSETTINGS; do
    _emit_kv "$SETTING" "$(get_field "$SETTING")";
  done;
fi) | if [ "$FORMAT" = "json" ]; then
  awk '{ lines[NR] = $0 } END { if (NR > 0) sub(/,$/, "", lines[NR]); for (i = 1; i <= NR; i++) print lines[i]; print "}" }';
else
  cat;
fi > "$OUT";

[ "$INSTALL" ] || cat "$OUT";
