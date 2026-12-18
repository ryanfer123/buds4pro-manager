#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swiftc -module-cache-path "$PWD/.build/cache" Sources/Models/{LevelScale,R640,BudsLaunchPolicy,LowBatteryAlertPolicy,FocusEQ,EqualizerPreset,BudsStatus,BudsModel,NoiseControlMode,TouchControls}.swift Sources/Bluetooth/{CRC16,MessageId,SppMessage}.swift Tests/main.swift -o .build/check
.build/check
