#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build

APP_NAME="MyBuds"
# Stage a fresh bundle to prevent old images or signatures leaking into a rebuild.
STAGING=$(mktemp -d "$PWD/.build/stage.XXXXXXXX")
APP_BUNDLE="$STAGING/$APP_NAME.app"
SDK_PATH=$(xcrun --show-sdk-path)

echo "Building $APP_NAME..."

swiftc -parse-as-library \
  -module-cache-path "$PWD/.build/cache" -j 4 -O \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK_PATH" \
  -framework IOBluetooth \
  -framework UserNotifications \
  -framework CoreBluetooth \
  -framework ServiceManagement \
  -framework AppKit \
  -framework SwiftUI \
  Sources/Models/BudsModel.swift \
  Sources/Models/LevelScale.swift \
  Sources/Models/LowBatteryAlertPolicy.swift \
  Sources/Models/Buds4Settings.swift \
  Sources/Models/BudsStatus.swift \
  Sources/Models/NoiseControlMode.swift \
  Sources/Models/FocusEQ.swift \
  Sources/Models/EqualizerPreset.swift \
  Sources/Models/TouchControls.swift \
  Sources/Diagnostics/DiagnosticsLog.swift \
  Sources/Bluetooth/MultipointProtocol.swift \
  Sources/Bluetooth/MultipointSession.swift \
  Sources/Views/MultipointView.swift \
  Sources/Bluetooth/AudioRoute.swift \
  Sources/Bluetooth/CRC16.swift \
  Sources/Bluetooth/MessageId.swift \
  Sources/Bluetooth/SppMessage.swift \
  Sources/Bluetooth/BluetoothManager.swift \
  Sources/App/PreviewRenderer.swift \
  Sources/Views/BudsArt.swift \
  Sources/Views/GlassKit.swift \
  Sources/Views/AncStrengthStepper.swift \
  Sources/Views/ListenModePicker.swift \
  Sources/Views/MotionView.swift \
  Sources/Views/MenuPopoverView.swift \
  Sources/Views/ShortcutsSetupView.swift \
  Sources/Views/ConnectToastView.swift \
  Sources/Views/DashboardView.swift \
  Sources/Views/SoundAncView.swift \
  Sources/Views/EqualizerView.swift \
  Sources/Views/EarbudControlsView.swift \
  Sources/Views/FindMyEarbudsView.swift \
  Sources/Views/AboutView.swift \
  Sources/Views/PopoverView.swift \
  Sources/App/ConnectionAutoLaunch.swift \
  Sources/App/LaunchAtLogin.swift \
  Sources/App/AppUpdates.swift Sources/App/MenuBarPreferences.swift \
  Sources/App/StatusBarController.swift \
  Sources/App/LowBatteryAlerts.swift \
  Sources/App/AppDelegate.swift \
  Sources/App/MyBudsApp.swift \
  -o "$APP_NAME"

echo "Creating app bundle..."

mkdir -p "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"
mkdir -p "$APP_BUNDLE/Contents/Library/LaunchAgents"
swiftc -parse-as-library -module-cache-path "$PWD/.build/cache" -O \
  -target arm64-apple-macosx14.0 -sdk "$SDK_PATH" -framework AppKit -framework CoreAudio \
  Sources/Models/BudsModel.swift Sources/Models/NoiseControlMode.swift \
  Sources/Models/BudsLaunchPolicy.swift Sources/Watcher/MyBudsWatcher.swift \
  -o "$APP_BUNDLE/Contents/MacOS/MyBudsWatcher"
agent_plist=Sources/Watcher/local.ryanfernandes.budspanel.watcher.plist
plutil -lint "$agent_plist"
cp "$agent_plist" "$APP_BUNDLE/Contents/Library/LaunchAgents/"

mv -f "$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"
cp Sources/Resources/Info.plist "$APP_BUNDLE/Contents/"
cp LICENSE "$APP_BUNDLE/Contents/Resources/Budsy-LICENSE.txt"
cp Sources/Resources/{MyBuds.icns,BudsPair.png} "$APP_BUNDLE/Contents/Resources/"

# Optional local resources, kept outside the repository.
for art in .build/samsung-artwork/Buds-*.png .build/local-icons/{MyBuds.icns,Buds4ProStatusGlyph.png}; do
  if [ -f "$art" ]; then cp "$art" "$APP_BUNDLE/Contents/Resources/"; fi
done

# Copy localization bundles (*.lproj) so the app follows the Mac's language.
for lproj in Sources/Resources/*.lproj; do
  [ -d "$lproj" ] && cp -R "$lproj" "$APP_BUNDLE/Contents/Resources/"
done

# Prefer a stable signing identity when supplied. An ad-hoc signature is
# tied to one build, so macOS can ask again when a new executable replaces it.
identity="${CODE_SIGN_IDENTITY:--}"
if [[ "$identity" == "-" ]]; then
  echo "Local ad-hoc signing. A changed build may require Bluetooth consent again."
fi
codesign --force --options runtime --sign "$identity" --identifier local.ryanfernandes.budspanel.watcher \
  "$APP_BUNDLE/Contents/MacOS/MyBudsWatcher"
codesign --force --options runtime --sign "$identity" --identifier local.ryanfernandes.budspanel "$APP_BUNDLE"
codesign --verify --deep --strict --verbose "$APP_BUNDLE"
if [[ -e "$APP_NAME.app" ]]; then
  mv "$APP_NAME.app" "$STAGING/previous.app"
fi
mv "$APP_BUNDLE" "$APP_NAME.app"
echo "Done! Run with: open $APP_NAME.app"
