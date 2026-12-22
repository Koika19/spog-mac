#!/usr/bin/env bash
# Собирает Spog для подключённого iPhone, подписывает вашей командой Xcode
# (Personal Team) и устанавливает приложение на телефон.
# Builds Spog for a connected iPhone, signs it with your Xcode team
# (Personal Team), and installs it on the phone.
#
# Usage / Использование:
#   ios/install_iphone.sh            # первое подключённое физическое устройство
#   ios/install_iphone.sh <UDID>     # конкретный iPhone по UDID
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUNDLE_ID="com.koika19.spog-ios"
DEVICES_JSON="$(mktemp -t spog-devices)"
trap 'rm -f "$DEVICES_JSON"' EXIT

xcrun devicectl list devices --json-output "$DEVICES_JSON" --timeout 8 >/dev/null 2>&1 || true

UDID="${1:-}"
if [[ -z "$UDID" ]]; then
    UDID="$(python3 - "$DEVICES_JSON" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(0)
candidates = []
for dev in data.get("result", {}).get("devices", []):
    hw = dev.get("hardwareProperties", {})
    cp = dev.get("connectionProperties", {})
    if hw.get("platform") != "iOS" or hw.get("reality") != "physical":
        continue
    if cp.get("pairingState") != "paired":
        continue
    udid = hw.get("udid") or dev.get("identifier")
    if not udid:
        continue
    score = 0
    if "iPhone" in (hw.get("deviceType") or ""):
        score += 2
    if cp.get("tunnelState") in ("connected", "available"):
        score += 4
    if cp.get("transportType") == "wired":
        score += 1
    candidates.append((-score, udid))
candidates.sort()
if candidates:
    print(candidates[0][1])
PY
)"
fi

if [[ -z "$UDID" ]]; then
    echo "Не найден подключённый iPhone. Подключите телефон кабелем, разблокируйте его и нажмите «Доверять». / No connected iPhone found. Connect it with a cable, unlock it, and tap Trust." >&2
    exit 1
fi

echo "==> iPhone: $UDID"
python3 ios/generate_project.py

echo "==> Сборка и подпись / Building and signing…"
xcodebuild \
    -project ios/SpogIOS.xcodeproj \
    -scheme SpogIOS \
    -configuration Debug \
    -destination "platform=iOS,id=$UDID" \
    -derivedDataPath build/ios-device \
    -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration \
    build

APP="build/ios-device/Build/Products/Debug-iphoneos/SpogIOS.app"
if [[ ! -d "$APP" ]]; then
    echo "Сборка не создала $APP / Build did not produce $APP" >&2
    exit 1
fi

echo "==> Установка на iPhone / Installing on iPhone…"
xcrun devicectl device install app --device "$UDID" "$APP"

echo "==> Запуск / Launching…"
xcrun devicectl device process launch --device "$UDID" "$BUNDLE_ID" || true

echo "Готово. Spog установлен на iPhone. / Done. Spog is installed on your iPhone."
