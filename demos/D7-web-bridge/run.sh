#!/usr/bin/env bash
# D7 演示桥一键运行。前置：python/.venv 已装 requirements.txt（含 aiohttp）。
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../.." && pwd)"
PY="${PY:-$REPO_ROOT/python/.venv/bin/python}"
# 默认 Host 与 demos/README.md 基线一致（192.168.12.167，TLS，SAN 含 LAN IP）；
# CA 默认取仓库内 server-tls-test/certs/ca.crt，不再依赖 $HOME 下的手工拷贝。
export ORK_HOST="${ORK_HOST:-192.168.12.167}" ORK_PORT="${ORK_PORT:-37564}"
export ORK_TLS="${ORK_TLS:-1}" ORK_CA_FILE="${ORK_CA_FILE:-$REPO_ROOT/server-tls-test/certs/ca.crt}" ORK_SERVER_NAME="${ORK_SERVER_NAME:-ork-test.local}"
if [[ "$ORK_TLS" == "1" && ! -f "$ORK_CA_FILE" ]]; then
  echo "❌ ORK_CA_FILE 不存在: $ORK_CA_FILE" >&2
  echo "   请设置 ORK_CA_FILE 指向 Host 的私有 CA（ca.crt）。" >&2
  exit 1
fi
exec "$PY" "$HERE/bridge.py"
