#!/system/bin/sh
# Nobi_Integrity_Fix — Settings & Target Backup/Restore Controller
# Archives nobi/ config, spoof.conf, apps.map, packages, imported keyboxes,
# and custom.pif.prop into a single portable .tar.gz bundle.

CONFIG_DIR="${CONFIG_DIR:-/data/adb/tricky_store}"
AS_CFG_ROOT="${AS_CFG_ROOT:-$CONFIG_DIR}"
case "$0" in
    */*) MODPATH="${MODPATH:-$(cd "${0%/*}" 2>/dev/null && pwd)}" ;;
    *)   MODPATH="${MODPATH:-/data/adb/modules/tricky_store}" ;;
esac
[ -f "$MODPATH/as_store.sh" ] && . "$MODPATH/as_store.sh" && as_init

BACKUP_DIR="$CONFIG_DIR/nobi/backups"
[ -d "$BACKUP_DIR" ] || mkdir -p "$BACKUP_DIR" 2>/dev/null
[ -d "$BACKUP_DIR" ] && chmod 700 "$BACKUP_DIR" 2>/dev/null
[ -d "$BACKUP_DIR" ] && [ -w "$BACKUP_DIR" ] || BACKUP_DIR="$CONFIG_DIR"

_is_safe_xml_name() {
    case "$1" in
        ""|keybox.xml|*..*|-*|*/*) return 1 ;;
    esac
    printf '%s\n' "$1" | grep -Eq '^[A-Za-z0-9_][A-Za-z0-9_.-]*\.xml$'
}

TAR="tar"
if ! tar --help >/dev/null 2>&1; then
    for bb in /data/adb/ksu/bin/busybox /data/adb/magisk/busybox /data/adb/ap/bin/busybox; do
        [ -x "$bb" ] && TAR="$bb tar" && break
    done
fi

do_export() {
    _stamp=$(date +%Y%m%d-%H%M%S 2>/dev/null)
    _name="Nobi_Integrity_Fix-backup${_stamp:+-$_stamp}.tar.gz"
    _out="$BACKUP_DIR/$_name"
    _items=""

    for _rel in nobi/config nobi/spoof.conf nobi/apps.map nobi/packages nobi/imported custom.pif.prop; do
        [ -f "$CONFIG_DIR/$_rel" ] && [ ! -L "$CONFIG_DIR/$_rel" ] && _items="$_items $_rel"
    done
    for _xf in "$CONFIG_DIR"/*.xml; do
        [ -f "$_xf" ] && [ ! -L "$_xf" ] && [ -s "$_xf" ] || continue
        _bn="${_xf##*/}"
        _is_safe_xml_name "$_bn" || continue
        _items="$_items $_bn"
    done
    [ -f "$CONFIG_DIR/nobi/keybox_backup.xml" ] && [ ! -L "$CONFIG_DIR/nobi/keybox_backup.xml" ] \
        && [ -s "$CONFIG_DIR/nobi/keybox_backup.xml" ] && _items="$_items nobi/keybox_backup.xml"

    [ -n "$_items" ] || { echo "ERR: nothing to back up"; exit 1; }

    # shellcheck disable=SC2086
    if ( umask 077 && cd "$CONFIG_DIR" && $TAR -czf "$_out" -- $_items 2>/dev/null ); then
        chmod 600 "$_out" 2>/dev/null
        echo "$_out"
        exit 0
    fi
    if [ "$BACKUP_DIR" != "$CONFIG_DIR" ]; then
        _out="$CONFIG_DIR/$_name"
        # shellcheck disable=SC2086
        if ( umask 077 && cd "$CONFIG_DIR" && $TAR -czf "$_out" -- $_items 2>/dev/null ); then
            chmod 600 "$_out" 2>/dev/null
            echo "$_out"
            exit 0
        fi
    fi
    echo "ERR: backup archive creation failed"
    exit 1
}

do_list() {
    for _dir in "$BACKUP_DIR" /sdcard "$CONFIG_DIR"; do
        [ -d "$_dir" ] || continue
        for _f in "$_dir"/Nobi_Integrity_Fix-backup*.tar.gz; do
            [ -f "$_f" ] && [ -s "$_f" ] && echo "$_f"
        done
    done | awk '!seen[$0]++'
}

do_restore() {
    _arc="$1"
    case "$_arc" in
        -*) _arc="./$_arc" ;;
    esac
    [ -f "$_arc" ] && [ -s "$_arc" ] || { echo "ERR: backup archive not found"; exit 1; }

    # Validate archive readability, non-emptiness, member paths, and regular-file types
    _list=$($TAR -tzf "$_arc" 2>/dev/null) || { echo "ERR: unreadable archive"; exit 1; }
    [ -n "$_list" ] || { echo "ERR: empty archive"; exit 1; }

    _vlist=$($TAR -tvzf "$_arc" 2>/dev/null) || { echo "ERR: unreadable archive listing"; exit 1; }
    [ -n "$_vlist" ] || { echo "ERR: empty archive listing"; exit 1; }

    _n_list=$(printf '%s\n' "$_list" | wc -l)
    _n_vlist=$(printf '%s\n' "$_vlist" | wc -l)
    [ "$_n_list" -eq "$_n_vlist" ] || { echo "ERR: malformed archive listing"; exit 1; }

    _bad_type=$(printf '%s\n' "$_vlist" | grep -Ev '^-' | head -1)
    [ -z "$_bad_type" ] || { echo "ERR: non-regular entry in archive"; exit 1; }

    _bad_link=$(printf '%s\n' "$_vlist" | grep -E ' -> | link to ' | head -1)
    [ -z "$_bad_link" ] || { echo "ERR: link entry in archive"; exit 1; }

    _bad=$(printf '%s\n' "$_list" | grep -E '(^/|^-|(^|/)\.\.(/|$))' | head -1)
    [ -z "$_bad" ] || { echo "ERR: unsafe path in archive: $_bad"; exit 1; }

    _bad_kb=$(printf '%s\n' "$_list" | grep -Fx -e 'keybox.xml' | head -1)
    [ -z "$_bad_kb" ] || { echo "ERR: refusing to overwrite keybox.xml"; exit 1; }

    _bad_name=$(printf '%s\n' "$_list" | grep -Ev '^(nobi/(config|spoof\.conf|apps\.map|packages|imported|keybox_backup\.xml)|custom\.pif\.prop|[A-Za-z0-9_][A-Za-z0-9_.-]*\.xml)$' | head -1)
    [ -z "$_bad_name" ] || { echo "ERR: unexpected entry in archive: $_bad_name"; exit 1; }

    mkdir -p "$CONFIG_DIR/nobi" 2>/dev/null || { echo "ERR: cannot create config dir"; exit 1; }
    chmod 700 "$CONFIG_DIR/nobi" 2>/dev/null
    ( umask 077 && $TAR -xzf "$_arc" -C "$CONFIG_DIR" 2>/dev/null ) || { echo "ERR: extract failed"; exit 1; }
    chmod 600 "$CONFIG_DIR/nobi/config" "$CONFIG_DIR/nobi/state" "$CONFIG_DIR/nobi/keybox_backup.xml" "$CONFIG_DIR/custom.pif.prop" "$CONFIG_DIR"/*.xml 2>/dev/null

    command -v as_seed >/dev/null 2>&1 && as_seed
    command -v as_notify >/dev/null 2>&1 && as_notify
    [ -s "$CONFIG_DIR/custom.pif.prop" ] && [ -f "$MODPATH/engine.sh" ] && (
        . "$MODPATH/engine.sh" 2>/dev/null
        command -v engine_install_pif >/dev/null 2>&1 && engine_install_pif "$CONFIG_DIR/custom.pif.prop" >/dev/null 2>&1
    )
    [ -s "$MODPATH/build_target_txt.sh" ] && sh "$MODPATH/build_target_txt.sh" "$CONFIG_DIR/target.txt" >/dev/null 2>&1
    [ -s "$MODPATH/sync_patch.sh" ] && sh "$MODPATH/sync_patch.sh" boot >/dev/null 2>&1
    command -v as_killpi >/dev/null 2>&1 && as_killpi
    echo "OK: restored from ${_arc##*/}"
}

case "${1:-}" in
    export)  do_export ;;
    list)    do_list ;;
    restore) do_restore "$2" ;;
    *)       echo "Usage: backup_ctl.sh {export|list|restore <archive>}"; exit 1 ;;
esac
