#!/usr/bin/env bash
# 还原并校验本仓全部 0.2.5 / ABI 3 交付载荷（macOS Release/Debug、Windows Release/Debug、UPM 双包）。
#
# 用法：bash scripts/install_libs.sh
#
# Windows 的 ork_static.lib 原始体积为 109 MB / 136 MB，超过 GitHub 100 MB 单文件限制，
# 因此以 ork_static.lib.gz 入库；本脚本解压还原为 ork_static.lib，并按各包 manifest.json
# 的 archives.merged.sha256 与 SHA256SUMS.txt 逐项校验。
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PY=$(command -v python3 || command -v python || true)
if [ -z "$PY" ]; then
    echo "错误：需要 python3（用于 gzip 解压与 SHA256 校验）" >&2
    exit 2
fi

"$PY" - "$ROOT" <<'PYEOF'
import gzip, hashlib, json, os, sys

root = sys.argv[1]
lib_root = os.path.join(root, "cpp", "lib")
dirs = ["macos-arm64", "macos-arm64-debug", "windows-x64", "windows-x64-debug"]

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def check_sums(directory):
    sums = os.path.join(directory, "SHA256SUMS.txt")
    with open(sums, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            want, rel = line.split(None, 1)
            path = os.path.join(directory, rel)
            if not os.path.isfile(path):
                sys.exit("FAIL  %s missing: %s" % (sums, rel))
            got = sha256(path)
            if got != want:
                sys.exit("FAIL  %s mismatch: %s\n  want %s\n  got  %s" % (sums, rel, want, got))

ok = True
for d in dirs:
    p = os.path.join(lib_root, d)
    man = json.load(open(os.path.join(p, "manifest.json"), encoding="utf-8-sig"))
    merged = man["archives"]["merged"]
    want_sha, want_bytes = merged["sha256"], int(merged["bytes"])
    lib_name = "libork_static.a" if d.startswith("macos") else "ork_static.lib"
    lib_path = os.path.join(p, lib_name)
    gz_path = os.path.join(p, lib_name + ".gz")

    if os.path.isfile(gz_path):
        if not (os.path.isfile(lib_path) and sha256(lib_path) == want_sha):
            with gzip.open(gz_path, "rb") as src, open(lib_path, "wb") as dst:
                while True:
                    chunk = src.read(1 << 20)
                    if not chunk:
                        break
                    dst.write(chunk)
            print("EXTRACT %s -> %s" % (os.path.basename(gz_path), lib_name))
    if not os.path.isfile(lib_path):
        sys.exit("FAIL  %s missing" % lib_path)
    got_sha, got_bytes = sha256(lib_path), os.path.getsize(lib_path)
    if got_sha != want_sha or got_bytes != want_bytes:
        sys.exit("FAIL  %s mismatch\n  want %s (%d B)\n  got  %s (%d B)"
                 % (lib_path, want_sha, want_bytes, got_sha, got_bytes))
    check_sums(p)
    print("OK    %-18s %-8s ABI %s  %s  %s  %s"
          % (d, man["package"]["version"], man["abi"]["version"],
             man["build"]["configuration"], lib_name, got_sha[:12]))

for extra in [os.path.join(root, "cpp", "include"), os.path.join(root, "unity")]:
    if os.path.isfile(os.path.join(extra, "SHA256SUMS.txt")):
        check_sums(extra)
        print("OK    %s" % os.path.relpath(extra, root))
PYEOF
