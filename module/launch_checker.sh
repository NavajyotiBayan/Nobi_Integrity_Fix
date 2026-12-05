#!/system/bin/sh
# Nobi_Integrity_Fix — launch_checker.sh
# Exclusively detects and launches Play Integrity API Checker by Nikolas Spyridakis (gr.nikolasspyr.integritycheck).
# If not installed, redirects to Google Play Store for installation.

TARGET_PKG="gr.nikolasspyr.integritycheck"
IS_INSTALLED=0

# 1. Direct package manager path lookup
if pm path "$TARGET_PKG" 2>/dev/null | grep -q "package:" || \
   cmd package path "$TARGET_PKG" 2>/dev/null | grep -q "package:"; then
    IS_INSTALLED=1
# 2. Direct data directory existence check (instant & root-safe)
elif [ -d "/data/data/$TARGET_PKG" ] || [ -d "/data/user/0/$TARGET_PKG" ]; then
    IS_INSTALLED=1
# 3. Package list query
elif pm list packages 2>/dev/null | grep -q "^package:$TARGET_PKG\$" || \
     cmd package list packages 2>/dev/null | grep -q "^package:$TARGET_PKG\$"; then
    IS_INSTALLED=1
# 4. App directory scan in /data/app
elif ls -d /data/app/*"$TARGET_PKG"* 2>/dev/null | grep -q "$TARGET_PKG"; then
    IS_INSTALLED=1
fi

if [ "$IS_INSTALLED" -eq 1 ]; then
    echo "LAUNCH:$TARGET_PKG"
    # Launch primary activity directly, fallback to standard launcher intent, fallback to monkey
    am start --user 0 -n "$TARGET_PKG/.MainActivity" >/dev/null 2>&1 || \
    am start -n "$TARGET_PKG/.MainActivity" >/dev/null 2>&1 || \
    am start --user 0 -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$TARGET_PKG" >/dev/null 2>&1 || \
    am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$TARGET_PKG" >/dev/null 2>&1 || \
    monkey -p "$TARGET_PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
    exit 0
else
    echo "NOT_INSTALLED:$TARGET_PKG"
    # Redirect to Google Play Store exclusively for gr.nikolasspyr.integritycheck
    am start --user 0 -a android.intent.action.VIEW -d "market://details?id=$TARGET_PKG" >/dev/null 2>&1 || \
    am start -a android.intent.action.VIEW -d "market://details?id=$TARGET_PKG" >/dev/null 2>&1 || \
    am start --user 0 -a android.intent.action.VIEW -d "https://play.google.com/store/apps/details?id=$TARGET_PKG" >/dev/null 2>&1 || \
    am start -a android.intent.action.VIEW -d "https://play.google.com/store/apps/details?id=$TARGET_PKG" >/dev/null 2>&1
    exit 1
fi
