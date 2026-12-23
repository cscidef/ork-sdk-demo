# Harmonia Ork SDK 下载与接入（给开发）

仓库地址：https://github.com/cscidef/ork-sdk-demo.git
分支：`feat/ork-lib-update-20261102`（克隆：`git clone -b feat/ork-lib-update-20261102 https://github.com/cscidef/ork-sdk-demo.git`）

当前唯一有效版本：**ABI v3 / native 0.2.5 / UPM 0.3.5**。旧的 0.2.4（ABI 2）、0.2.3（ABI 1）已停用，库和头文件不要跨版本混用。

## 一、四个 C/C++ 静态库（正式 + Debug 都在本仓）

| 目录 | 平台 / 配置 | 库文件 | 还原后 SHA256 前 12 位 |
|---|---|---|---|
| `cpp/lib/macos-arm64/` | macOS arm64 正式 Release | `libork_static.a` | `792637f9275f` |
| `cpp/lib/macos-arm64-debug/` | macOS arm64 Debug | `libork_static.a` | `fc94ff12936a` |
| `cpp/lib/windows-x64/` | Windows x64 正式 Release `/MD` | `ork_static.lib`（由 `.gz` 还原） | `9d99e7c88bad` |
| `cpp/lib/windows-x64-debug/` | Windows x64 Debug `/MDd` | `ork_static.lib`（由 `.gz` 还原） | `6ac599721331` |

C ABI 头文件：`cpp/include/ork/sdk/c/`（`ork_abi.h`、`ork_client_abi.h`、`ork_export.h`，`ORK_ABI_VERSION = 3`）。

Windows 原始 `.lib` 为 109 MB / 136 MB，超过 GitHub 单文件 100 MB 限制，因此以 `ork_static.lib.gz`（28 MB / 30 MB）入库。克隆后执行一键解压 + 校验脚本：

```bash
# macOS / Linux / Git Bash
bash scripts/install_libs.sh
```

```powershell
# Windows PowerShell
powershell -ExecutionPolicy Bypass -File scripts\install_libs.ps1
```

脚本会把两个 Windows `.gz` 解压成 `ork_static.lib`，并按各目录 `manifest.json` 的 `archives.merged.sha256` 与 `SHA256SUMS.txt` 校验全部载荷；四库全对会输出 `ALL OK`。

## 二、Unity（UPM）双包

- `unity/com.fai-link.ork-0.3.5.tgz`：正式包，Bootstrap 走 `Tls`
- `unity/com.fai-link.ork-0.3.5-debug.1.tgz`：调试包，`PlaintextDev`，目标地址 `127.0.0.1`

哈希见 `unity/SHA256SUMS.txt`。

## 三、接入要点

1. Windows C++ 静态库必须 `/MD`（Debug 用 `/MDd`）并定义 `ORK_STATIC`，系统库最小集 `user32.lib crypt32.lib`；TLS ON、明文 OFF，第三方符号已私有化，可与宿主自带 OpenSSL / BoringSSL / libsodium 同链。
2. macOS 链接需 `-lc++`，最低部署目标 26.0。
3. 本轮 ABI v3 新增 `OrkDisconnect_ConnectFailed = 8`，用于区分「初次连接失败」与「连上后断开」；`OrkStats.disconnects_by_reason` 扩为 9 槽；旧枚举 0–7 不变，C ABI 仍为 22 个 `ork_*` 函数。
4. 头文件与库必须同版本配套，禁止用 ABI 2 的旧头配 ABI 3 的库。
