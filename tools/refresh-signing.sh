#!/bin/bash
#
# Re-signs and reinstalls Cambio on the iPhone before the free personal team's
# 7-day provisioning profile expires.
#
# The catch this script exists for: rebuilding alone does NOT extend anything.
# While the cached profile is still valid, Xcode reuses it and the expiry date
# never moves, so the app dies on day 7 regardless of how often you install.
# The only way to get a fresh window is to throw the cached profile away and
# let -allowProvisioningUpdates ask Apple for a new one.
#
# It decides on its own whether a refresh is due, so it can run every day and
# catch up after the Mac has been off. State lives in the derived data folder
# and records what is actually installed on the device, not what was built:
# a failed install must not look like a successful refresh.

set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUNDLE_ID="com.hilary.cambio"
TEAM_ID="26FK2RH8F9"
DERIVED="$PROJECT_DIR/.build-device"
LOG_DIR="$DERIVED/logs"
LOG="$LOG_DIR/refresh.log"
STATE="$DERIVED/refresh-state"
CONFIGURATION="Release"
# Refresh this many days before the profile dies, so a Mac that stays off for a
# couple of days still leaves the app alive.
MARGIN_DAYS=2

export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

mkdir -p "$LOG_DIR"

log() {
    printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$LOG"
}

notify() {
    # Best effort: a notification is a courtesy, never a reason to fail.
    /usr/bin/osascript -e "display notification \"$1\" with title \"Cambio\"" >/dev/null 2>&1 || true
}

die() {
    log "FAILED: $*"
    notify "No se pudo re-firmar: $*"
    exit 1
}

# Epoch seconds of a provisioning profile's ExpirationDate. plistlib avoids the
# locale-dependent date parsing that `date -j -f` would need.
profile_expiry() {
    local profile="$1" decoded
    decoded="$(mktemp -t cambio-profile)" || return 1
    /usr/bin/security cms -D -i "$profile" > "$decoded" 2>/dev/null || { rm -f "$decoded"; return 1; }
    /usr/bin/python3 - "$decoded" <<'PY'
import datetime, plistlib, sys
with open(sys.argv[1], "rb") as handle:
    profile = plistlib.load(handle)
expiry = profile.get("ExpirationDate")
if not isinstance(expiry, datetime.datetime):
    sys.exit(1)
if expiry.tzinfo is None:
    expiry = expiry.replace(tzinfo=datetime.timezone.utc)
print(int(expiry.timestamp()))
PY
    local status=$?
    rm -f "$decoded"
    return $status
}

human() {
    /bin/date -r "$1" '+%Y-%m-%d %H:%M'
}

find_device() {
    if [[ -n "${CAMBIO_UDID:-}" ]]; then
        echo "$CAMBIO_UDID"
        return 0
    fi
    /usr/bin/xcrun devicectl list devices 2>/dev/null \
        | /usr/bin/awk '/iPhone/ && /\(UDID\)/ { print $3; exit }'
}

force=0
[[ "${1:-}" == "--force" ]] && force=1

log "--- refresh run (force=$force) ---"

# --- Is a refresh due? ------------------------------------------------------
now=$(date +%s)
due=1
if [[ -f "$STATE" && $force -eq 0 ]]; then
    installed_expiry=$(/usr/bin/awk '{print $1}' "$STATE")
    if [[ "$installed_expiry" =~ ^[0-9]+$ ]]; then
        refresh_at=$(( installed_expiry - MARGIN_DAYS * 86400 ))
        if (( now < refresh_at )); then
            log "profile on the device is good until $(human "$installed_expiry"); next refresh after $(human "$refresh_at"). Nothing to do."
            exit 0
        fi
        log "profile on the device expires $(human "$installed_expiry"): refresh due."
    fi
fi

# --- Throw the cached profile away so Apple issues a new window -------------
# Only this app's profiles: the folder also holds unrelated ones.
profile_dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
dropped=0
if [[ -d "$profile_dir" ]]; then
    for candidate in "$profile_dir"/*.mobileprovision; do
        [[ -e "$candidate" ]] || continue
        if /usr/bin/security cms -D -i "$candidate" 2>/dev/null | /usr/bin/grep -q "$BUNDLE_ID"; then
            rm -f "$candidate" && dropped=$(( dropped + 1 ))
        fi
    done
fi
log "dropped $dropped cached profile(s) for $BUNDLE_ID"

# --- Build a freshly signed app --------------------------------------------
build_log="$LOG_DIR/refresh-build.log"
log "building $CONFIGURATION for a generic iOS device"
if ! /usr/bin/xcodebuild \
        -project "$PROJECT_DIR/CambioApp.xcodeproj" \
        -scheme CambioApp \
        -configuration "$CONFIGURATION" \
        -destination 'generic/platform=iOS' \
        -derivedDataPath "$DERIVED" \
        -allowProvisioningUpdates \
        DEVELOPMENT_TEAM="$TEAM_ID" \
        CODE_SIGN_STYLE=Automatic \
        build > "$build_log" 2>&1; then
    tail -5 "$build_log" >> "$LOG"
    die "the build failed (see $build_log)"
fi

app="$DERIVED/Build/Products/$CONFIGURATION-iphoneos/CambioApp.app"
profile="$app/embedded.mobileprovision"
[[ -d "$app" ]] || die "no app at $app"
[[ -f "$profile" ]] || die "the built app carries no provisioning profile"

fresh_expiry=$(profile_expiry "$profile") || die "could not read the expiry of the new profile"
if (( fresh_expiry <= now )); then
    die "Apple returned a profile that is already expired ($(human "$fresh_expiry"))"
fi
log "new profile valid until $(human "$fresh_expiry")"

# --- Install on the device --------------------------------------------------
udid=$(find_device)
[[ -n "$udid" ]] || die "no iPhone paired with this Mac"
log "installing on $udid"
install_log="$LOG_DIR/refresh-install.log"
if ! /usr/bin/xcrun devicectl device install app --device "$udid" "$app" > "$install_log" 2>&1; then
    tail -5 "$install_log" >> "$LOG"
    die "the install failed: is the iPhone unlocked and on this Wi-Fi?"
fi

# The state records what reached the phone, so a failed install retries tomorrow
# instead of pretending the app is safe.
printf '%s %s\n' "$fresh_expiry" "$udid" > "$STATE"

# --- Relaunch it so the new signature takes effect --------------------------
if /usr/bin/xcrun devicectl device process launch --device "$udid" "$BUNDLE_ID" >> "$install_log" 2>&1; then
    log "relaunched $BUNDLE_ID"
else
    log "installed, but the relaunch was refused (the app opens by hand)"
fi

log "OK: Cambio is signed until $(human "$fresh_expiry")"
notify "Cambio re-firmada hasta $(human "$fresh_expiry")"
exit 0
