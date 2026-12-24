#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PID_FILE="${SCRIPT_DIR}/.server.pid"
LOG_FILE="${SCRIPT_DIR}/server.log"

# Detect platform (this is the single place platform detection lives)
OS="$(uname -s)"
ARCH="$(uname -m)"
case "${OS}-${ARCH}" in
    Darwin-arm64) PLATFORM="macos-arm64" ;;
    Linux-x86_64) PLATFORM="linux-x64" ;;
    *) echo "ERROR: Unsupported platform: ${OS}-${ARCH}"; echo "See server/README.md for supported platforms."; exit 1 ;;
esac

BIN="${SCRIPT_DIR}/../server/${PLATFORM}/bin/embed_minimal"

if [[ ! -f "$BIN" ]]; then
    echo "ERROR: Server binary not found: $BIN"
    echo "Run scripts/pack_server.sh first, or see server/${PLATFORM}/README.md"
    exit 1
fi

# 配置体检：YAML 同一映射内重复键是非法的，但多数解析器静默"取第一个/最后一个"，
# 结果会随解析器/重排而变。0.2.3 曾因此把 TLS 证书路径变成空串 → fail closed。
if command -v python3 >/dev/null 2>&1; then
    if ! python3 "${SCRIPT_DIR}/../scripts/check_yaml_dup_keys.py" --quiet "${SCRIPT_DIR}"/config/*.yaml; then
        echo "ERROR: 配置文件存在重复键，已拒绝启动（先按上面提示删掉其中一份）。"
        exit 1
    fi
fi

# Check if already running
if [[ -f "$PID_FILE" ]]; then
    OLD_PID=$(cat "$PID_FILE")
    if kill -0 "$OLD_PID" 2>/dev/null; then
        echo "Server already running (PID $OLD_PID). Use stop.sh first."
        exit 1
    fi
    rm -f "$PID_FILE"
fi

# Check port availability
GAME_PORT=${GAME_PORT:-37564}
if lsof -i ":${GAME_PORT}" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "ERROR: Port ${GAME_PORT} is already in use."
    echo "Set GAME_PORT env var to use a different port."
    exit 1
fi

# The engine's log sink writes to <workspace>/logs/ork.log (see config/log.yaml);
# spdlog's file sink does not create parent directories, so make it here.
mkdir -p "${SCRIPT_DIR}/logs"

echo "Starting Ork demo server (${PLATFORM})..."
echo "  Binary: $BIN"
echo "  Port:   $GAME_PORT"
echo "  Log:    $LOG_FILE"

# Start server
# cd 到本目录：network.yaml 里的 TLS 证书相对路径（certs/server.crt 等）
# 按进程 cwd 解析，不依赖仓库在磁盘上的绝对位置。
cd "$SCRIPT_DIR"
"$BIN" --gamePort "$GAME_PORT" --workspace "${SCRIPT_DIR}" > "$LOG_FILE" 2>&1 &
SERVER_PID=$!
echo "$SERVER_PID" > "$PID_FILE"

# Wait briefly and check it's still alive
sleep 1
if ! kill -0 "$SERVER_PID" 2>/dev/null; then
    echo "ERROR: Server failed to start. Check $LOG_FILE"
    rm -f "$PID_FILE"
    cat "$LOG_FILE"
    exit 1
fi

echo "Server started (PID $SERVER_PID)"
echo "  TCP bootstrap: localhost:${GAME_PORT}"
echo "  UDP/KCP:       localhost:${GAME_PORT}  (UDP shares the same port)"
