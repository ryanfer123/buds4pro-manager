#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swiftc -module-cache-path "$PWD/.build/cache" Sources/Models/{LevelScale,Buds4Settings,BudsLaunchPolicy,LowBatteryAlertPolicy,FocusEQ,EqualizerPreset,BudsStatus,BudsModel,NoiseControlMode,TouchControls}.swift Sources/App/AppUpdates.swift Sources/App/MenuBarPreferences.swift Sources/Diagnostics/DiagnosticsLog.swift Sources/Bluetooth/{CRC16,MessageId,SppMessage,MultipointProtocol}.swift Tests/main.swift -o .build/check
.build/check
