#!/usr/bin/env bash
# Builds Party Roller for the iOS simulator, runs it on a fresh simulator, and saves
# screenshots of each screen. Used by CI (the first time the app actually runs) and
# for App Store screenshots. Needs a Mac with Xcode; no Apple account or signing.
#
#   ios/scripts/screenshots.sh [output folder]      (default: ios/screenshots)
#
# Environment:
#   DEVICE_TYPES  simulator models to try, best first, separated by commas
#                 (default: iPhone 17 Pro, iPhone 16 Pro, iPhone 17, iPhone 16 — the
#                 "iPhone with Dynamic Island, medium display" size App Store Connect requires)
#
# The app shows a fixed party when launched with -ScreenshotScreen <screen>; see
# ScreenshotDemo in swift/Sources/RollerKit. Each launch is checked: the app must still
# be running and must have written its "ready" note, or the script fails.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"          # ios/
out="${1:-$here/screenshots}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
derived="$here/build/DerivedData"
device_types="${DEVICE_TYPES:-iPhone 17 Pro,iPhone 16 Pro,iPhone 17,iPhone 16}"

echo "== Building for the simulator"
xcodebuild build \
  -project "$here/PartyRoller.xcodeproj" -scheme PartyRoller -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
  CODE_SIGNING_ALLOWED=NO -quiet
app="$derived/Build/Products/Debug-iphonesimulator/PartyRoller.app"
test -d "$app" || { echo "No app at $app"; exit 1; }
# Simulators on Apple silicon need at least an ad-hoc signature.
codesign --force --sign - --timestamp=none "$app"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")"

echo "== Checking the built app's settings"
check_key() {
  local key="$1" want="$2" got
  got="$(/usr/libexec/PlistBuddy -c "Print $key" "$app/Info.plist" 2>/dev/null || echo MISSING)"
  if [[ "$got" != "$want" ]]; then echo "Info.plist $key is '$got', expected '$want'"; exit 1; fi
  echo "  $key = $got"
}
check_key ITSAppUsesNonExemptEncryption false
check_key CFBundleShortVersionString 1.0
check_key CFBundleDisplayName "Party Roller"
test -f "$app/PrivacyInfo.xcprivacy" || { echo "PrivacyInfo.xcprivacy is not in the app"; exit 1; }
test -f "$app/Assets.car" || { echo "The asset catalog (app icon) is not in the app"; exit 1; }
test -f "$app/rules/races.json" || { echo "rules/ is not in the app"; exit 1; }
echo "  privacy manifest, asset catalog and rules are in the app"

echo "== Picking a simulator"
read -r device_type runtime < <(xcrun simctl list -j devicetypes runtimes | DEVICE_TYPES="$device_types" python3 -c '
import json, os, sys
data = json.load(sys.stdin)
wanted = [n.strip() for n in os.environ["DEVICE_TYPES"].split(",")]
types = {t["name"]: t["identifier"] for t in data["devicetypes"]}
runtimes = [r for r in data["runtimes"] if r.get("isAvailable") and r["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.iOS")]
runtimes.sort(key=lambda r: [int(x) for x in r["version"].split(".")], reverse=True)
for name in wanted:
    if name not in types: continue
    for r in runtimes:
        if any(d.get("identifier") == types[name] for d in r.get("supportedDeviceTypes", [])):
            print(types[name], r["identifier"]); sys.exit(0)
sys.exit("None of these simulators is available: " + ", ".join(wanted))
')
echo "  $device_type on $runtime"
udid="$(xcrun simctl create "Party Roller screenshots" "$device_type" "$runtime")"
cleanup() { xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true; xcrun simctl delete "$udid" >/dev/null 2>&1 || true; }
trap cleanup EXIT

xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$udid" "$app"

# shoot <file name> <screen> [extra launch arguments...]
shoot() {
  local name="$1" screen="$2"; shift 2
  local data marker
  data="$(xcrun simctl get_app_container "$udid" "$bundle_id" data)"
  marker="$data/Documents/screenshot-ready.txt"
  rm -f "$marker"
  xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
  xcrun simctl launch "$udid" "$bundle_id" -ScreenshotScreen "$screen" "$@" >/dev/null
  for _ in $(seq 1 30); do [[ -f "$marker" ]] && break; sleep 1; done
  sleep 3   # let the pushed screen settle
  if [[ ! -f "$marker" ]]; then echo "  $name: the app never got ready"; exit 1; fi
  if [[ "$(cat "$marker")" != "ok $screen" ]]; then echo "  $name: $(cat "$marker")"; exit 1; fi
  local running
  running="$(xcrun simctl spawn "$udid" launchctl list)"
  if ! grep -q "UIKitApplication:$bundle_id" <<<"$running"; then
    echo "  $name: the app is no longer running (crashed?)"; exit 1
  fi
  xcrun simctl io "$udid" screenshot --type=png "$out/$name.png" >/dev/null
  # App Store Connect refuses images with an alpha channel; JPEG has none.
  sips -s format jpeg -s formatOptions 92 "$out/$name.png" --out "$out/$name.jpg" >/dev/null
  echo "  $name: $(sips -g pixelWidth -g pixelHeight "$out/$name.png" | awk '/pixel/ {printf "%s ", $2}')"
}

echo "== Screenshots (light, default text size) for App Store Connect"
xcrun simctl ui "$udid" appearance light
shoot 1-roll roll
shoot 2-detail detail
shoot 3-roster roster
shoot 4-about about

echo "== Review shots (not for the App Store): largest accessibility text, dark mode"
shoot review-detail-largest-text detail -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL
shoot review-roll-largest-text roll -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL
xcrun simctl ui "$udid" appearance dark
shoot review-roll-dark roll
shoot review-detail-dark detail

echo "Saved to $out"
