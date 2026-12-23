#!/usr/bin/env bash
# 可选：从本地 harmonia_ork 的 dist/windows 同步 0.2.5 / ABI 3 Windows 正式包到 cpp/lib/windows-x64。
# 常规使用不需要本脚本：四个 0.2.5 / ABI 3 静态库已随本仓提供（Windows 以 .gz 压缩入库），
# clone 后执行 bash scripts/install_libs.sh（或 install_libs.ps1）解压并校验即可。
#
# 用法：
#   ORK_REPO=/path/to/harmonia_ork bash scripts/fetch_windows_payload.sh
#   bash scripts/fetch_windows_payload.sh /path/to/harmonia_ork
#
# 脚本复制 lib + manifest.json，并按 manifest 里的 archives.merged.sha256 校验。
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST="$REPO_ROOT/cpp/lib/windows-x64"

ORK_REPO=${ORK_REPO:-${1:-}}
if [ -z "$ORK_REPO" ]; then
    for cand in "$REPO_ROOT/../harmonia_ork" "$HOME/hadoWorld/HADO-PROJ/harmonia_ork"; do
        if [ -f "$cand/dist/windows/lib/ork_static.lib" ]; then
            ORK_REPO=$cand
            break
        fi
    done
fi
if [ -z "$ORK_REPO" ]; then
    echo "错误：找不到 harmonia_ork。请显式指定：" >&2
    echo "  ORK_REPO=/path/to/harmonia_ork bash $0" >&2
    exit 2
fi

SRC="$ORK_REPO/dist/windows"
for f in lib/ork_static.lib manifest.json; do
    if [ ! -f "$SRC/$f" ]; then
        echo "错误：缺少 $SRC/$f" >&2
        echo "      先在 harmonia_ork 用 -RequireClean 打 Windows 正式包（见 dist/windows/README.md）。" >&2
        exit 2
    fi
done

mkdir -p "$DEST"
cp "$SRC/lib/ork_static.lib" "$DEST/ork_static.lib"
cp "$SRC/manifest.json"      "$DEST/manifest.json"

PY=$(command -v python3 || command -v python || true)
if [ -z "$PY" ]; then
    echo "错误：需要 python3 或 python 来校验哈希（Git Bash 自带 python 即可）。" >&2
    exit 2
fi

"$PY" - "$DEST" <<'PYEOF'
import hashlib, json, os, sys

dest = sys.argv[1]
man = json.load(open(os.path.join(dest, "manifest.json"), encoding="utf-8-sig"))
merged = man["archives"]["merged"]
want, want_bytes = merged["sha256"], int(merged["bytes"])
path = os.path.join(dest, "ork_static.lib")

h = hashlib.sha256()
size = 0
with open(path, "rb") as f:
    for chunk in iter(lambda: f.read(1 << 20), b""):
        h.update(chunk)
        size += len(chunk)
got = h.hexdigest()

if got != want or size != want_bytes:
    sys.exit("错误：ork_static.lib 校验失败\n  want %s (%d B)\n  got  %s (%d B)"
             % (want, want_bytes, got, size))

sec = man.get("security", {})
print("OK  ork_static.lib  %d B" % size)
print("    sha256  : %s" % got)
print("    package : %s" % man["package"]["sdk_id"])
print("    source  : %s (dirty=%s)" % (man["source"]["git_sha_short"], man["source"]["git_dirty"]))
print("    abi %s / tls %s / plaintext %s"
      % (man["abi"]["version"], sec.get("bootstrap_tls"), sec.get("plaintext_bootstrap_compiled")))
PYEOF
