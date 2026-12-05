#!/system/bin/sh
# Nobi_Integrity_Fix — clean_gms.sh (v1.0.2)
# Deep Clean Google Play Services (GMS) attestation and DroidGuard cache.
#
# Unlike naive process-killing scripts that leave stale DroidGuard databases,
# this performs a surgical flush of attestation databases (dg.db, snet.db) and
# volatile caches so newly pushed keybox.xml or spoofed profiles take effect
# INSTANTLY without wiping user Google accounts or requiring device reboots.

if [ "$USER" != "root" ] && [ "$(id -u 2>/dev/null)" != "0" ] && [ "$(whoami 2>/dev/null)" != "root" ]; then
    echo "ERR: clean_gms requires root permissions"
    exit 1
fi

echo "=========================================="
echo "🛡️ Nobi Deep Clean GMS Attestation Cache"
echo "=========================================="

# 1. Recycle GMS & Play Store processes without am force-stop on GMS
# (force-stop com.google.android.gms tears down bound apps including root managers)
echo "• Stopping Google Play Services & Play Store..."
am force-stop com.android.vending >/dev/null 2>&1
am kill com.google.android.gms >/dev/null 2>&1
killall -9 com.google.android.gms.unstable >/dev/null 2>&1
killall -9 com.android.vending >/dev/null 2>&1
killall -9 com.android.vending:background >/dev/null 2>&1
killall -9 com.android.vending:quick_launch >/dev/null 2>&1

# 2. Surgical deletion of DroidGuard & attestation cache files
# SAFEGUARD: Never delete accounts.db, gservices.db or user credentials!
echo "• Purging DroidGuard & SafetyNet databases..."
rm -f /data/data/com.google.android.gms/databases/dg.db* >/dev/null 2>&1
rm -f /data/data/com.google.android.gms/databases/snet.db* >/dev/null 2>&1
rm -f /data/user_de/0/com.google.android.gms/databases/dg.db* >/dev/null 2>&1
rm -f /data/user_de/0/com.google.android.gms/databases/snet.db* >/dev/null 2>&1

echo "• Flushing GMS and Play Store volatile caches..."
rm -rf /data/data/com.google.android.gms/cache/* >/dev/null 2>&1
rm -rf /data/data/com.google.android.gms/code_cache/* >/dev/null 2>&1
rm -rf /data/user_de/0/com.google.android.gms/cache/* >/dev/null 2>&1
rm -rf /data/user_de/0/com.google.android.gms/code_cache/* >/dev/null 2>&1
rm -rf /data/data/com.google.android.gms/app_dg_cache/* >/dev/null 2>&1
rm -rf /data/data/com.android.vending/cache/* >/dev/null 2>&1
rm -rf /data/data/com.android.vending/code_cache/* >/dev/null 2>&1

# 3. Clean stale Chimera module cache if present
rm -f /data/data/com.google.android.gms/files/chimera-cache/* >/dev/null 2>&1

# 4. Trigger GMS re-initialization
echo "• Re-initializing Google Play Services..."
am broadcast -a com.google.android.gms.INITIALIZE -p com.google.android.gms >/dev/null 2>&1

echo "✅ GMS Attestation Cache Clean Complete."
echo "Fresh DroidGuard evaluation will execute on next check."
exit 0
