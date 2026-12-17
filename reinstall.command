#!/bin/bash
# Rebuilds TweetSnap and reinstalls it on your iPhone, with a fresh 7 days before it expires.
# Double-click this file in Finder, or run ./reinstall.command in Terminal.
#
# It works by cable only, and the Mac and iPhone are paired just for the install. A paired Mac can install
# apps over Wi-Fi, so the script always unpairs at the end, even if something fails or you stop it.

cd "$(dirname "$0")" || exit 1

BUNDLE_ID="com.techikansh.TweetSnap"
BUILD="$HOME/Library/Caches/TweetSnap"
LOG="$BUILD/build.log"
INSTALL_LOG="$BUILD/install.log"
APP="$BUILD/Build/Products/Release-iphoneos/TweetSnap.app"
WORK="$(mktemp -d)"
PHONE_ID=""
mkdir -p "$BUILD"

# Prints "<id> <paired|unpaired> <model>" for the first iPhone connected by cable.
# One that is only on Wi-Fi is ignored on purpose.
find_iphone() {
  xcrun devicectl list devices --json-output "$WORK/devices.json" >/dev/null 2>&1
  /usr/bin/python3 - "$WORK/devices.json" <<'EOF'
import json, sys
try:
    devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    sys.exit()
for d in devices:
    hardware, connection = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
    # An unpaired iPhone may not say what it is yet, so only skip devices that say they are something else.
    if connection.get("transportType") == "wired" and hardware.get("reality", "physical") == "physical" \
            and hardware.get("deviceType", "iPhone") == "iPhone":
        print(hardware.get("udid") or d["identifier"],
              "paired" if connection.get("pairingState") == "paired" else "unpaired",
              hardware.get("marketingName", "iPhone"))
        break
EOF
}

# Checks our iPhone however it is connected, so pulling the cable early can't hide that it is still paired.
is_paired() {
  xcrun devicectl list devices --json-output "$WORK/devices.json" >/dev/null 2>&1
  /usr/bin/python3 - "$WORK/devices.json" "$PHONE_ID" <<'EOF'
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    if sys.argv[2] in (d.get("identifier"), d.get("hardwareProperties", {}).get("udid")):
        sys.exit(0 if d.get("connectionProperties", {}).get("pairingState") == "paired" else 1)
sys.exit(1)
EOF
}

finish() {
  trap - INT TERM HUP
  if [ -n "$PHONE_ID" ]; then
    xcrun devicectl manage unpair --device "$PHONE_ID" >> "$INSTALL_LOG" 2>&1
    if is_paired; then
      echo "WARNING: the iPhone is still paired with this Mac, so it can still be reached over Wi-Fi."
      echo "To unpair it yourself: xcrun devicectl manage unpair --device $PHONE_ID"
    else
      echo "Unpaired. This Mac can't reach the iPhone until you plug it in and pair again."
    fi
  fi
  rm -rf "$WORK"
  echo
  exit "$1"
}
trap 'echo; finish 1' INT TERM HUP

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "Xcode isn't available. Install it from the App Store and open it once, then try again."
  finish 1
fi

echo "Looking for your iPhone..."
PHONE="$(find_iphone)"
while [ -z "$PHONE" ]; do
  read -r -p "Not found. Plug it in with a cable and unlock it, then press Return (Ctrl-C to stop). " || finish 1
  PHONE="$(find_iphone)"
done
echo "Found $(echo "$PHONE" | cut -d' ' -f3-)."

# Xcode reuses a saved signing profile until it runs out, which would keep the old expiry date.
# Deleting ours makes it ask Apple for new ones.
find "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" -name '*.mobileprovision' 2>/dev/null |
  while read -r profile; do
    security cms -D -i "$profile" 2>/dev/null > "$WORK/profile.plist"
    case "$(plutil -extract Entitlements.application-identifier raw -o - "$WORK/profile.plist" 2>/dev/null)" in
      *."$BUNDLE_ID" | *."$BUNDLE_ID".Share) rm "$profile" ;;
    esac
  done

build() {
  xcodebuild -project TweetSnap.xcodeproj -scheme TweetSnap -configuration Release \
    -destination "generic/platform=iOS" -derivedDataPath "$BUILD" -allowProvisioningUpdates build > "$LOG" 2>&1
}

# If Xcode is open, it can replace the new profile halfway through the first build. The second one works.
echo "Building..."
if ! build && ! build; then
  echo
  echo "The build failed:"
  grep "error:" "$LOG" | sort -u | head -5
  echo
  echo "If it mentions an account, signing or a profile, open Xcode > Settings, sign in to your Apple ID again, and retry."
  echo "Full log: $LOG"
  finish 1
fi

# Pairing comes after the build, so the two are paired for as short a time as possible.
: > "$INSTALL_LOG"
PHONE_ID="${PHONE%% *}"
if ! is_paired; then
  echo "Pairing... If the iPhone asks, tap Trust and enter your passcode."
  for _ in $(seq 20); do
    xcrun devicectl manage pair --device "$PHONE_ID" >> "$INSTALL_LOG" 2>&1
    is_paired && break
    sleep 3
  done
  if ! is_paired; then
    echo
    echo "The iPhone didn't pair. Unlock it, run this again, and tap Trust when it asks."
    echo "Full log: $INSTALL_LOG"
    finish 1
  fi
fi

# Right after connecting, the first attempt can fail, and the next one works.
echo "Installing..."
installed=""
for attempt in 1 2 3; do
  if xcrun devicectl device install app --device "$PHONE_ID" "$APP" >> "$INSTALL_LOG" 2>&1; then
    installed=yes
    break
  fi
  [ "$attempt" -lt 3 ] && echo "The iPhone didn't answer. Trying again..." && sleep 3
done

if [ -z "$installed" ]; then
  echo
  echo "The install failed. Unlock the iPhone, check the cable, and run this again."
  grep -iE "error|reason" "$INSTALL_LOG" | sort -u | head -5
  echo "Full log: $INSTALL_LOG"
  finish 1
fi

EXPIRES="$(security cms -D -i "$APP/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw -o - -)"
SECONDS_UTC="$(date -j -u -f "%Y-%m-%dT%H:%M:%SZ" "$EXPIRES" +%s)"
echo
echo "Done. TweetSnap works until $(date -r "$SECONDS_UTC" "+%A %d %B, %H:%M")."
finish 0
