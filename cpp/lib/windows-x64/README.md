# Windows x64 载荷 — 0.2.3 正式包（库文件不入库）

本目录对应 `harmonia_ork` 的 `dist/windows/` **正式 Release 包**（`/MD`）。
`ork_static.lib` 本身 **不在本仓跟踪**：110,220,092 B 超过 GitHub 单文件 100 MB
硬限制，推不上去，也不该让每个 clone 的人拉一百多兆。`manifest.json` 在库里，
所以 capabilities、来源提交、哈希都能离线看到。

```
ork_static.lib      ← 不在仓内，需本地放入（见下节）
manifest.json       打包来源与安全事实（configure 会读它）
SHA256SUMS.txt      逐文件校验（ork_static.lib 的期望哈希以注释形式留在这里）
README.md           本文件
```

三份 C ABI 头不放这里，在 `cpp/include/ork/sdk/c/`（`ork_abi.h` / `ork_client_abi.h` /
`ork_export.h`）；macOS 与 Windows 载荷共用同一套头。macOS 载荷（`../macos-arm64/`，
9,583,728 B）在限额内，仍然入库，clone 即用。

## 取库文件（一条命令）

```bash
# 在本仓根目录执行；ORK_REPO 指向 harmonia_ork 工作副本
ORK_REPO=/Users/<you>/hadoWorld/HADO-PROJ/harmonia_ork \
  bash scripts/fetch_windows_payload.sh
```

脚本会复制 `dist/windows/lib/ork_static.lib` 与 `dist/windows/manifest.json`，并按
`manifest.json` 里的 `archives.merged.sha256` 校验；不需要脚本就手工两步：

```bash
cp "$ORK_REPO/dist/windows/lib/ork_static.lib" cpp/lib/windows-x64/
cp "$ORK_REPO/dist/windows/manifest.json"      cpp/lib/windows-x64/
shasum -a 256 -c cpp/lib/windows-x64/SHA256SUMS.txt     # manifest.json: OK
```

`ork_static.lib` 的期望值（0.2.3 正式包）：

```
84be7264614dfcc2d5fbeb4af959c355adc00b6ff5a1ac2e01c43c5d81fc51c2  ork_static.lib   110,220,092 B
```

来源提交与包 ID 一律以 `manifest.json` 的 `source.git_sha` / `package.sdk_id` 为准，
重打后随包更新，不要在别处写死。

---

## 为什么可以直接放正式包

ADR-0002 起 Host C ABI 升到 v2（`OrkHostConfig` 96 B），补上了
`bootstrap_security_mode` / `tls_cert_file` / `tls_key_file` /
`tls_handshake_timeout_ms`，不再把 Bootstrap 通道硬映射为明文；Windows 构建也编入了
TLS 1.3（vcpkg 静态 OpenSSL 3.6.5）。因此 `plaintext_bootstrap_compiled=false` 的
正式包**可以起 TLS 服务端**，只要给证书/私钥即可。demo 的
`demo_support_c.h::ork_demo_bootstrap_mode()` 会读 `manifest.json` 自动选 `Tls`，
Host 与 Client 同源；`ORK_BOOTSTRAP=tls|plaintext` 可显式覆盖（选 `plaintext` 时正式包
会 fail closed，属预期）。

| 项 | 本目录（`cpp/lib/windows-x64`） | `dist/windows-debug` |
| --- | --- | --- |
| 包 ID | `ork-static-sdk-0.2.3-windows-x64` | `…-debug` |
| 来源 | `1cfde4f47`（`git_dirty=false`） | `4c78db277`（`git_dirty=false`） |
| CRT | `/MD` | `/MDd`（不可混链） |
| `bootstrap_tls` | `enabled` | `enabled` |
| `plaintext_bootstrap_compiled` | `false` | `false` |
| ABI | 2（`OrkHostConfig` 96 B） | 2 |
| 成员 | 1320（含 `zz-ork-common-defs.obj`） | 1320 |

macOS 载荷（`../macos-arm64/`）同样是 0.2.3 正式包（来源 `89bf90e5`），能力面一致：
TLS ON、明文 OFF。四个 OpenSSL common 暂定定义已改名 `orkloc_*` 并补真实定义，
宿主同名符号不会被静默合并。

---

## 构建与测试

```powershell
cd cpp
cmake -S . -B build-win -A x64 `
      -DCMAKE_TOOLCHAIN_FILE=C:\vcpkg\scripts\buildsystems\vcpkg.cmake `
      -DVCPKG_TARGET_TRIPLET=x64-windows-static-md
cmake --build build-win --config Release --parallel 8
cd build-win
ctest -C Release --output-on-failure
```

configure 阶段应该出现：

```
--   payload : merged archive (...\cpp\lib\windows-x64\ork_static.lib)
--   package : ork-static-sdk-0.2.3-windows-x64 — built from 1cfde4f47...
--   plaintext bootstrap: OFF
--   tls channel        : ON
```

`plaintext bootstrap` 与 `tls channel` 都从 `manifest.json` 自动读取；确实要覆盖时才用
`-DORK_PLAINTEXT_BOOTSTRAP=ON|OFF` / `-DORK_HAS_TLS=ON|OFF`。TLS 模式需要测试证书
（`ORK_TLS_CERT` / `ORK_TLS_KEY` / `ORK_TLS_CA`，或 `$ORK_REPO/build/tls-test-certs/`，
由 harmonia_ork 的 `scripts/gen_test_certs.sh` 生成，仅测试用、绝不入库）。

> **证据边界**：本目录在 0.2.0 dev 包时期做过 Windows 11 + MSVC 19.44 的
> `ctest 3/3` 与 5 个 demo 实跑（见 git 历史）。0.2.3 正式包只做了打包器侧全量门禁、
> 十二键 SUMMARY `result=PASS` 与 SHA256SUMS 回读，**Windows 侧 demo 实机复跑尚未执行**，
> 不能把旧结果当成本包的验证证据。

---

## 常见错误

- `Missing merged Ork archive` / `Missing Ork static library` → 库里没有 `ork_static.lib`，
  按上面「取库文件」放进来（注意是 `dist/windows/lib/` 下那个，不是 `dist/windows-debug/`）。
- `LNK2019` / `LNK4217` 一片 → `ORK_STATIC` 没生效。`FindOrk.cmake` 已自动定义；在别的工程里消费要自己加。
- `LNK2038: RuntimeLibrary 不匹配` → `/MT` 与 `/MD` 混用。triplet 必须是 `x64-windows-static-md`。
- `ork_host_create` 报缺少 `tls_cert_file` / `tls_key_file` → 正式包默认 TLS，需要给证书；或显式 `ORK_BOOTSTRAP=plaintext`（会 fail closed，属预期）。
- `ork_host_create` 报 `PlaintextDevelopment is not compiled into this build` → 选了明文模式但链的是正式包；改用 TLS 或换 dev-only 包。
- configure 里 `package : no manifest.json` → 只拷了 `.lib` 没拷 `manifest.json`，能力开关退化成默认值。
