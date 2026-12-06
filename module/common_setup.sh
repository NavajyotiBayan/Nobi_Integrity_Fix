# Remove any definitely conflicting modules that are installed
if [ -d /data/adb/modules/safetynet-fix ]; then
    touch /data/adb/modules/safetynet-fix/remove
    ui_print "! Universal SafetyNet Fix (USNF) module will be removed on next reboot"
fi

# Replace/hide conflicting custom ROM injection app folders/files to disable them
MAGISK_WHITEOUT=false
if [ -f /data/adb/magisk/util_functions.sh ]; then
    _mv=$(grep -m1 '^MAGISK_VER_CODE=' /data/adb/magisk/util_functions.sh 2>/dev/null | cut -d= -f2 | tr -cd '0-9')
    case "$_mv" in ''|*[!0-9]*) ;; *) [ "$_mv" -ge 28102 ] && MAGISK_WHITEOUT=true ;; esac
    unset _mv
fi

LIST="$MODPATH/app_replace_list.txt"
[ -f "$MODPATH/custom.app_replace_list.txt" ] && LIST="$MODPATH/custom.app_replace_list.txt"
for APP in $(grep -v '^#' "$LIST" 2>/dev/null); do
    if [ -e "$APP" ]; then
        case $APP in
            /system/*) PREFIX="" ;;
            *) PREFIX=/system ;;
        esac
        HIDEPATH="$MODPATH$PREFIX$APP"
        if [ -d "$APP" ]; then
            $MAGISK_WHITEOUT || mkdir -p "$HIDEPATH"
            if [ "$KSU" = "true" -o "$APATCH" = "true" ]; then
                setfattr -n trusted.overlay.opaque -v y "$HIDEPATH"
            elif $MAGISK_WHITEOUT; then
                mkdir -p "$(dirname "$HIDEPATH")"
                mknod "$HIDEPATH" c 0 0
            else
                touch "$HIDEPATH/.replace"
            fi
        else
            mkdir -p "$(dirname "$HIDEPATH")"
            if [ "$KSU" = "true" -o "$APATCH" = "true" -o "$MAGISK_WHITEOUT" = "true" ]; then
                mknod "$HIDEPATH" c 0 0
            else
                touch "$HIDEPATH"
            fi
        fi
        case $APP in
            */overlay/*)
                CFG=$(echo "$APP" | grep -oE '.*/overlay')/config/config.xml
                if [ -f "$CFG" ]; then
                    APK=""
                    if [ -d "$APP" ]; then
                        for _f in "$APP"/*.apk; do [ -e "$_f" ] && { APK=$(readlink -f "$_f"); break; }; done
                    else
                        case "$APP" in *.apk) APK=$(readlink -f "$APP") ;; esac
                    fi
                    if [ -s "$APK" ] && command -v strings >/dev/null 2>&1; then
                        PKGNAME=$(unzip -p "$APK" AndroidManifest.xml 2>/dev/null | tr -d '\0' | grep -oE 'android.*overlay' | strings | tr -d '\n' | sed -e 's/^android//' -e 's/application//' -e 's;*http.*res/android;;' -e 's/manifest//' -e 's/overlay$//' | grep -oE '[[:alnum:].-_].*overlay' | cut -d\  -f2)
                        if [ -n "$PKGNAME" ] && grep -q "overlay package=\"$PKGNAME" "$CFG"; then
                            HIDECFG="$MODPATH$PREFIX$CFG"
                            if [ ! -f "$HIDECFG" ]; then
                                mkdir -p "$(dirname "$HIDECFG")"
                                cp -af "$CFG" "$HIDECFG"
                            fi
                            sed -i 's;<overlay \(package="'"$PKGNAME"'".*\) />;<!-- overlay \1 -->;' "$HIDECFG"
                        fi
                    fi
                fi
            ;;
        esac
        _app_or_apk=0
        [ -d "$APP" ] && _app_or_apk=1
        case "$APP" in *.apk) _app_or_apk=1 ;; esac
        if [ "$_app_or_apk" = "1" ]; then
            ui_print "! $(basename "$APP" .apk) ROM app disabled, please uninstall any user app versions/updates after next reboot"
            [ -n "${HIDECFG:-}" ] && ui_print "!  + $PKGNAME entry commented out in copied overlay config"
        fi
    fi
done

# ROM spoof props (persist.sys.pihooks/pixelprops/etc.) are handled selectively by
# rom_spoof_block.sh according to the WebUI `rom_spoof_block` toggle.
