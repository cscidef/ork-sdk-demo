#!/usr/bin/env bash
# D4 · Unity Client Runtime（macOS，TLS）— batchmode 无人值守跑 EditMode 测试
# 前置：Harmonia-ArchDesign 构建好的 macOS ork.bundle（scripts/build_unity_plugin.sh）；Host 在 192.168.12.167:37564 TLS
set -euo pipefail
U="/Applications/Unity/Hub/Editor/2021.3.45f1/Unity.app/Contents/MacOS/Unity"
P="${1:-$HOME/hadoWorld/HADO-PROJ/ork-sdk-demo/unity-mac-test/UnityOrkTestMac}"
L="$(dirname "$P")"
"$U" -batchmode -nographics -projectPath "$P" -runTests -testPlatform EditMode \
  -testFilter OrkWeekend.Tests.OrkD4ClientTest -testResults "$L/d4_results.xml" -logFile "$L/d4_run.log"
echo "results: $L/d4_results.xml"
