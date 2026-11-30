#!/usr/bin/env bash
# D7 演示桥一键运行（macmini）。前置：python/.venv 已装 aiohttp；ORK_TLS=1 时需 ORK_CA_FILE。
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PY="${PY:-$HERE/../../python/.venv/bin/python}"
# 2026-11-27 起默认 Host 在 macmini（mac 走 Wi-Fi 有丢包）；身份名统一用证书 SAN 里的 ork-test.local
export ORK_HOST="${ORK_HOST:-192.168.12.86}" ORK_PORT="${ORK_PORT:-37564}"
export ORK_TLS="${ORK_TLS:-1}" ORK_CA_FILE="${ORK_CA_FILE:-$HOME/ork-sdk-demo/certs/ca.crt}" ORK_SERVER_NAME="${ORK_SERVER_NAME:-ork-test.local}"
exec "$PY" "$HERE/bridge.py"
