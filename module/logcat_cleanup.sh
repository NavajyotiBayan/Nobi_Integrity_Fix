#!/system/bin/sh
# logcat_cleanup.sh — logcat leak prevention
#
# Detection apps can scan logcat / ANR traces / tombstones for our tags or
# process names. This script:
#   1. Suppresses our log tags at the source via persist.log.tag.* props so
#      logd drops them before they ever reach a buffer (clean — no scrubbing).
#   2. Periodically sanitizes ANR/tombstone files by removing only our own
#      reference lines (per-line sed, never a full delete).
#
# Deliberately does NOT clear logcat buffers (`logcat -c`): a recently-cleared
# buffer is itself a detection signal, and wiping shared buffers would destroy
# other apps' logs. Source-level tag suppression (step 1) makes that
# unnecessary — our lines never enter the buffer in the first place.
#
# Opt out: logcat_cleanup=0 in nobi/config

MODDIR="${MODPATH:-$(dirname "$0")}"
[ -f "$MODDIR/as_store.sh" ] && . "$MODDIR/as_store.sh" && as_init
LOG_DIR="${AS_LOGS:-/data/adb/tricky_store/nobi/logs}"
mkdir -p "$LOG_DIR" 2>/dev/null

LOG_TAG="Nobi_Integrity_Fix"
LOG_FILE="$LOG_DIR/cleanup.log"
LOG_TAGS="Nobi_Integrity_Fix Nobi_Integrity_Fix-boot Nobi_Integrity_Fix-hourly Nobi_Integrity_Fix-unify Nobi_Integrity_Fix-proc Nobi_Integrity_Fix-keybox"

log_private() {
  local ts=$(date '+%m-%d %H:%M:%S' 2>/dev/null)
  echo "[$ts] $*" >> "$LOG_FILE" 2>/dev/null
  tail -n 200 "$LOG_FILE" > "$LOG_FILE.tmp.$$" 2>/dev/null && mv "$LOG_FILE.tmp.$$" "$LOG_FILE" 2>/dev/null || rm -f "$LOG_FILE.tmp.$$" 2>/dev/null
}

_stop_cleanup_loop() {
  if command -v st_get >/dev/null 2>&1; then
    _old_cl=$(st_get cleanup_loop 2>/dev/null | tr -cd '0-9')
    if [ -n "$_old_cl" ] && [ -d "/proc/$_old_cl" ] && tr '\0' ' ' < "/proc/$_old_cl/cmdline" 2>/dev/null | grep -q 'logcat_cleanup'; then
      kill "$_old_cl" 2>/dev/null || kill -9 "$_old_cl" 2>/dev/null
    fi
    command -v st_del >/dev/null 2>&1 && st_del cleanup_loop
  fi
}

if [ "${1:-start}" = "stop" ]; then
  _stop_cleanup_loop
  for t in $LOG_TAGS; do
    resetprop -p --delete "persist.log.tag.$t" 2>/dev/null || resetprop --delete "persist.log.tag.$t" 2>/dev/null || true
  done
  log_private "logcat cleanup stopped & tag suppressions cleared"
  exit 0
fi

command -v as_on >/dev/null 2>&1 && { as_on logcat_cleanup || exit 0; }

# --- 1. Suppress our log tags at the source (logd drops them) ---
for t in $LOG_TAGS; do
  resetprop "persist.log.tag.$t" S 2>/dev/null
done

# Remove any lingering temp log files from previous runs
rm -f /data/local/tmp/Nobi_Integrity_Fix*.log 2>/dev/null

# --- 2. ANR / tombstone scrub (per-line sed, never full delete) ---
_scrub_file() {
  _sf="$1"
  [ -f "$_sf" ] && [ ! -L "$_sf" ] || return 1
  _now=$(date +%s 2>/dev/null || echo 0)
  _mt=$(stat -c %Y "$_sf" 2>/dev/null || echo 0)
  # Skip files written in the last 120s so we never clobber an active trace/tombstone.
  if [ "$_now" -gt 0 ] && [ "$_mt" -gt 0 ] && [ $((_now - _mt)) -lt 120 ]; then
    return 1
  fi
  grep -qE 'TEESimulator|aswatcher|Nobi_Integrity_Fix' "$_sf" 2>/dev/null || return 1
  _mode=$(stat -c %a "$_sf" 2>/dev/null)
  _own=$(stat -c '%u:%g' "$_sf" 2>/dev/null)
  sed -i "/$pat/d" "$_sf" 2>/dev/null || return 1
  [ -n "$_own" ] && chown "$_own" "$_sf" 2>/dev/null || :
  [ -n "$_mode" ] && chmod "$_mode" "$_sf" 2>/dev/null || :
  command -v restorecon >/dev/null 2>&1 && restorecon "$_sf" 2>/dev/null || :
  return 0
}

scrub_traces() {
  local changed=0
  local pat='TEESimulator\|aswatcher\|Nobi_Integrity_Fix\|libinject\|libTEESimulator\|supervisor'

  if [ -f "${AS_DIR:-/data/adb/tricky_store/nobi}/boot_guard" ] && grep -q '^pending=1' "${AS_DIR:-/data/adb/tricky_store/nobi}/boot_guard" 2>/dev/null; then
    return 0
  fi

  for anr in /data/anr/anr_* /data/anr/traces.txt; do
    if _scrub_file "$anr"; then
      log_private "sanitized ANR: $anr"
      changed=1
    fi
  done

  for tomb in /data/tombstones/tombstone_*; do
    if _scrub_file "$tomb"; then
      log_private "sanitized tombstone: $tomb"
      changed=1
    fi
  done

  [ "$changed" = 1 ] && log_private "traces scrubbed"
}

# --- 3. Periodic scrub daemon (stop any previous instance first) ---
_stop_cleanup_loop
{
  read _cl_pid _ < /proc/self/stat 2>/dev/null || _cl_pid=$$
  command -v st_set >/dev/null 2>&1 && st_set cleanup_loop "$_cl_pid"
  while true; do
    scrub_traces 2>/dev/null
    sleep 1800  # every 30 min
  done
} </dev/null >/dev/null 2>&1 &

log_private "logcat cleanup initialized"
