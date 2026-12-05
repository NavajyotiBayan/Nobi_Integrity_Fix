#!/system/bin/sh
# Nobi_Integrity_Fix — AVB0 Slot-Aware VBMeta Digest Calculator
# Reads AVB2.0 header sizes (authentication_data_block_size + auxiliary_data_block_size)
# on the active A/B slot and computes the exact signed vbmeta digest instead of
# hashing trailing zero-padding. Falls back to 64 KB if no AVB0 header is found.

SHA256=""
if command -v sha256sum >/dev/null 2>&1; then
    SHA256="sha256sum"
else
    for bb in /data/adb/ksu/bin/busybox /data/adb/magisk/busybox /data/adb/ap/bin/busybox; do
        [ -x "$bb" ] && SHA256="$bb sha256sum" && break
    done
fi
[ -n "$SHA256" ] || exit 1

_avb_len() {
    _blk="$1"
    [ -r "$_blk" ] || [ -b "$_blk" ] || return 1
    _hdr=$(dd if="$_blk" bs=256 count=1 2>/dev/null | od -An -tx1 -v 2>/dev/null | tr -s ' \n' ' ')
    [ -n "$_hdr" ] || return 1
    printf '%s\n' "$_hdr" | awk '
        function h2d(s,   i,c,v) {
            v=0; s=tolower(s)
            for(i=1;i<=length(s);i++){
                c=index("0123456789abcdef", substr(s,i,1))-1
                if(c>=0) v=v*16+c
            }
            return v
        }
        function u64be(a, off,   i,v) {
            v=0
            for(i=0;i<8;i++) v = v * 256 + h2d(a[off + i])
            return v
        }
        {
            n = split($0, a, " ")
            if (n < 28) exit 1
            if (tolower(a[1]) != "41" || tolower(a[2]) != "56" || tolower(a[3]) != "42" || tolower(a[4]) != "30") exit 1
            auth = u64be(a, 13)
            aux  = u64be(a, 21)
            tot  = 256 + auth + aux
            if (tot < 256 || tot > 1048576) exit 1
            printf "%.0f\n", tot
        }
    ' 2>/dev/null
}

_read_bytes() {
    head -c "$2" "$1" 2>/dev/null || dd if="$1" bs=1 count="$2" 2>/dev/null
}

_hash_avb_stream() {
    for _img in "$@"; do
        [ -n "$_img" ] || continue
        _sz=$(_avb_len "$_img")
        if [ -n "$_sz" ]; then
            _read_bytes "$_img" "$_sz"
        fi
    done | $SHA256 2>/dev/null | cut -d' ' -f1 | tr -d ' \t\r\n'
}

# Explicit file argument (for testing or custom vbmeta path)
if [ -n "${1:-}" ]; then
    _sz=$(_avb_len "$1")
    if [ -n "$_sz" ]; then
        _read_bytes "$1" "$_sz" | $SHA256 2>/dev/null | cut -d' ' -f1 | tr -d ' \t\r\n'
    else
        dd if="$1" bs=4096 count=16 2>/dev/null | $SHA256 2>/dev/null | cut -d' ' -f1 | tr -d ' \t\r\n'
    fi
    exit 0
fi

SLOT=$(getprop ro.boot.slot_suffix 2>/dev/null | tr -cd '_a-zA-Z0-9')
_find_blk() {
    _base="$1"
    for _p in \
        "/dev/block/by-name/${_base}${SLOT}" \
        "/dev/block/bootdevice/by-name/${_base}${SLOT}" \
        "/dev/block/by-name/${_base}" \
        "/dev/block/bootdevice/by-name/${_base}" \
        "/dev/block/by-name/${_base}_a"; do
        [ -e "$_p" ] && { echo "$_p"; return 0; }
    done
    return 1
}

VBMETA_MAIN=$(_find_blk vbmeta) || exit 1
_main_sz=$(_avb_len "$VBMETA_MAIN")
if [ -n "$_main_sz" ]; then
    VBMETA_SYS=$(_find_blk vbmeta_system 2>/dev/null || true)
    VBMETA_VEN=$(_find_blk vbmeta_vendor 2>/dev/null || true)
    _hash_avb_stream "$VBMETA_MAIN" "$VBMETA_SYS" "$VBMETA_VEN"
else
    dd if="$VBMETA_MAIN" bs=4096 count=16 2>/dev/null | $SHA256 2>/dev/null | cut -d' ' -f1 | tr -d ' \t\r\n'
fi
