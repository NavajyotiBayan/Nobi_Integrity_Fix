#!/system/bin/sh
# Nobi Integrity Fix - Target Applications Controller v1.0.2
# Author: NavajyotiBayan
# Manages /data/adb/tricky_store/nobi/apps.map and nobi/packages,
# then atomically triggers build_target_txt.sh.

MODPATH="${MODPATH:-/data/adb/modules/tricky_store}"
[ -d "$MODPATH" ] || MODPATH="$(cd "${0%/*}" 2>/dev/null && pwd)"
CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
NOBI_DIR="$CONFIG_DIR/nobi"
APPS_MAP="$NOBI_DIR/apps.map"
PACKAGES="$NOBI_DIR/packages"
IMPORTED="$NOBI_DIR/imported"
TARGET_TXT="$CONFIG_DIR/target.txt"

mkdir -p "$NOBI_DIR" 2>/dev/null
touch "$APPS_MAP" "$PACKAGES" 2>/dev/null

ACTION="${1:-}"
PKG="${2:-}"
MODE="${3:-}"
KB_ARG="${4:-}"

_rm_map() {
    [ -f "$APPS_MAP" ] || return 0
    awk -F'\t' -v p="$1" '$1 != p' "$APPS_MAP" 2>/dev/null > "$APPS_MAP.tmp.$$" || :
    mv -f "$APPS_MAP.tmp.$$" "$APPS_MAP" 2>/dev/null || rm -f "$APPS_MAP.tmp.$$" 2>/dev/null
}

_cur_spec() {
    [ -f "$APPS_MAP" ] || return 0
    awk -F'\t' -v p="$1" '$1 == p { print $2; exit }' "$APPS_MAP" 2>/dev/null
}

_cur_kb() {
    _sp=$(_cur_spec "$1")
    case "$_sp" in
        ""|off) echo "-" ;;
        *) _k=${_sp%%|*}; echo "${_k:-"-"}" ;;
    esac
}

_cur_mode() {
    _sp=$(_cur_spec "$1")
    case "$_sp" in
        ""|off)
            case "$1" in
                com.android.vending|com.google.android.gms|com.google.android.gsf) echo "gen" ;;
                *) echo "auto" ;;
            esac ;;
        *\|*) _m=${_sp#*|}; echo "${_m:-auto}" ;;
        *) echo "auto" ;;
    esac
}

_add_pkg() {
    case "$1" in
        com.android.vending|com.google.android.gms|com.google.android.gsf) return 0 ;;
    esac
    if [ -f "$PACKAGES" ]; then
        grep -vFx "$1" "$PACKAGES" 2>/dev/null > "$PACKAGES.tmp.$$" || :
        printf '%s\n' "$1" >> "$PACKAGES.tmp.$$"
        sort -u "$PACKAGES.tmp.$$" > "$PACKAGES.sorted.$$" 2>/dev/null && mv -f "$PACKAGES.sorted.$$" "$PACKAGES" 2>/dev/null || rm -f "$PACKAGES.sorted.$$" 2>/dev/null
        rm -f "$PACKAGES.tmp.$$" 2>/dev/null
    fi
}

_rm_pkg() {
    if [ -f "$PACKAGES" ]; then
        grep -vFx "$1" "$PACKAGES" 2>/dev/null > "$PACKAGES.tmp.$$" || :
        mv -f "$PACKAGES.tmp.$$" "$PACKAGES" 2>/dev/null || rm -f "$PACKAGES.tmp.$$" 2>/dev/null
    fi
}

case "$ACTION" in
    on|enable)
        [ -n "$PKG" ] || exit 1
        _kb=$(_cur_kb "$PKG")
        _rm_map "$PKG"
        if [ -n "$MODE" ]; then
            printf '%s\t%s|%s\n' "$PKG" "$_kb" "$MODE" >> "$APPS_MAP"
        elif [ "$_kb" != "-" ]; then
            printf '%s\t%s|auto\n' "$PKG" "$_kb" >> "$APPS_MAP"
        fi
        _add_pkg "$PKG"
        sh "$MODPATH/build_target_txt.sh" "$TARGET_TXT"
        exit 0
        ;;

    mode)
        [ -n "$PKG" ] && [ -n "$MODE" ] || exit 1
        if [ "$MODE" = "off" ]; then
            _rm_pkg "$PKG"
            _rm_map "$PKG"
            printf '%s\toff\n' "$PKG" >> "$APPS_MAP"
        else
            _kb="${KB_ARG:-$(_cur_kb "$PKG")}"
            _rm_map "$PKG"
            printf '%s\t%s|%s\n' "$PKG" "${_kb:-"-"}" "$MODE" >> "$APPS_MAP"
            _add_pkg "$PKG"
        fi
        sh "$MODPATH/build_target_txt.sh" "$TARGET_TXT"
        exit 0
        ;;

    set-kb)
        [ -n "$PKG" ] && [ -n "$MODE" ] || exit 1
        _kb="$MODE"
        [ "$_kb" = "keybox.xml" ] && _kb="-"
        _cm=$(_cur_mode "$PKG")
        _rm_map "$PKG"
        printf '%s\t%s|%s\n' "$PKG" "$_kb" "$_cm" >> "$APPS_MAP"
        _add_pkg "$PKG"
        sh "$MODPATH/build_target_txt.sh" "$TARGET_TXT"
        exit 0
        ;;

    kb-list)
        [ -s "$CONFIG_DIR/keybox.xml" ] && echo "keybox.xml"
        for _xf in "$CONFIG_DIR"/*.xml; do
            [ -s "$_xf" ] || continue
            _bn="${_xf##*/}"
            [ "$_bn" = "keybox.xml" ] && continue
            echo "$_bn"
        done
        exit 0
        ;;

    import-kb)
        _name=$(printf '%s' "$PKG" | tr -cd 'A-Za-z0-9._-')
        _src="$MODE"
        [ -n "$_name" ] && [ -s "$_src" ] || { echo "ERR: invalid name or file"; exit 1; }
        case "$_name" in *.xml) ;; *) _name="${_name}.xml" ;; esac
        [ "$_name" = "keybox.xml" ] && { echo "ERR: use main keybox importer for keybox.xml"; exit 1; }
        head -c 4096 "$_src" | grep -qiE '<[Kk]eybox|<AndroidAttestation' || { echo "ERR: invalid keybox XML"; exit 1; }
        cp -f "$_src" "$CONFIG_DIR/$_name.tmp.$$" 2>/dev/null && mv -f "$CONFIG_DIR/$_name.tmp.$$" "$CONFIG_DIR/$_name" || { rm -f "$CONFIG_DIR/$_name.tmp.$$"; exit 1; }
        chmod 600 "$CONFIG_DIR/$_name"
        touch "$IMPORTED" 2>/dev/null
        grep -Fxq "$_name" "$IMPORTED" 2>/dev/null || printf '%s\n' "$_name" >> "$IMPORTED"
        echo "$_name"
        exit 0
        ;;

    off|disable)
        [ -n "$PKG" ] || exit 1
        _rm_pkg "$PKG"
        _rm_map "$PKG"
        printf '%s\toff\n' "$PKG" >> "$APPS_MAP"
        sh "$MODPATH/build_target_txt.sh" "$TARGET_TXT"
        exit 0
        ;;

    rebuild)
        sh "$MODPATH/build_target_txt.sh" "$TARGET_TXT"
        exit 0
        ;;

    reset|reset_default|restore_default)
        rm -f "$APPS_MAP" "$PACKAGES" 2>/dev/null
        touch "$APPS_MAP" "$PACKAGES" 2>/dev/null
        if ! sh "$MODPATH/build_target_txt.sh" "$TARGET_TXT" 2>/dev/null && [ -s "$MODPATH/target.txt" ]; then
            cp -f "$MODPATH/target.txt" "$TARGET_TXT"
        fi
        chmod 644 "$TARGET_TXT" 2>/dev/null
        exit 0
        ;;

    *)
        echo "Usage: target_ctl.sh <on|off|mode|set-kb|kb-list|import-kb|rebuild|reset_default> [args...]"
        exit 1
        ;;
esac
