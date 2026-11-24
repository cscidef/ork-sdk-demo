# macOS arm64 payload — 放置清单

`FindOrk.cmake` 认两种载荷形态，**合并包优先**（目录里只要出现 `libork_static.a`
或 `ork_static.lib`，就按合并包处理，不再找五个分离库）。放其中一种进本目录即可。

---

## A. 合并包（交付物，推荐）

来源：`harmonia_ork` 里跑 `scripts/package/macos/pack_static.sh` 产出的
`dist/macos/`。

| 放到本目录的文件 | 从哪拷 | 必需 |
| --- | --- | --- |
| `libork_static.a` | `dist/macos/lib/libork_static.a` | **是** |
| `manifest.json` | `dist/macos/manifest.json` | 否，但放了 configure 会打出包版本与来源提交 |
| `SHA256SUMS.txt` | 由 `dist/macos/SHA256SUMS.txt` 改写成 **demo 布局** | 否，用来核对拷进来的是不是同一个包 |

三份 C ABI 头**不放这里**，覆盖到 `cpp/include/ork/sdk/c/`：

    cpp/include/ork/sdk/c/ork_abi.h
    cpp/include/ork/sdk/c/ork_client_abi.h
    cpp/include/ork/sdk/c/ork_export.h

合并包里 OpenSSL 3.6.3、libsodium、kcp、fmt 都已并入，**不需要**再放
`libssl.a` / `libcrypto.a` / `libsodium.a`，链了反而重复引入。OpenSSL **头文件**只有
C++ 消费者 include `<asio/ssl.hpp>` 时才需要（纯 C demo 用不到），Homebrew 装好即可，
找不到时传 `-DOPENSSL_ROOT_DIR=/opt/homebrew/opt/openssl@3`。

本包的最低部署目标是 **macOS 26.0**（取归档内所有 Mach-O 成员 `minos` 的最大值），
构建时 `-DCMAKE_OSX_DEPLOYMENT_TARGET` 不要低于 26.0，否则链接器会拒绝。

---

## B. 分离库（已移除）

旧的分离库回退形态（`libork_core.a` + `libork_platform.a` + `libkcp.a` / `libfmt.a` /
`libyaml-cpp.a`，外加外部 OpenSSL 与 libsodium）已随 C++ SDK 源码一并移除。
`FindOrk.cmake` 只认合并归档，找不到就直接在 configure 阶段报错，不再回落——所以本目录
必须存在 `libork_static.a`。

---

## 复制命令

```bash
ORK=/Users/<you>/hadoWorld/HADO-PROJ/harmonia_ork
DEMO=/Users/<you>/hadoWorld/HADO-PROJ/ork-sdk-demo

# 1) 库 + 元数据（合并包形态）
cp "$ORK/dist/macos/lib/libork_static.a" "$DEMO/cpp/lib/macos-arm64/"
cp "$ORK/dist/macos/manifest.json"       "$DEMO/cpp/lib/macos-arm64/"

# 2) 三份头
cp "$ORK/dist/macos/include/ork/sdk/c/"*.h "$DEMO/cpp/include/ork/sdk/c/"

# 3) 清单：交付包的 SHA256SUMS.txt 是「包内布局」（include/…、lib/…、README、
#    THIRD-PARTY-NOTICES），本目录是「demo 布局」（头在 ../../include，库平铺）。
#    不能直接 cp，否则 shasum -c 会有 5 条找不到文件。改成按 demo 布局重写路径、
#    去掉本目录没有的两份文档条目：
sed -e 's|  include/ork/sdk/c/|  ../../include/ork/sdk/c/|' \
    -e 's|  lib/libork_static.a|  libork_static.a|' \
    -e '/  README\.md$/d' -e '/  THIRD-PARTY-NOTICES\.md$/d' \
    "$ORK/dist/macos/SHA256SUMS.txt" > "$DEMO/cpp/lib/macos-arm64/SHA256SUMS.txt"

# 4) 校验（5 条全 OK）+ 确认拷进来的是打出来的那个包
cd "$DEMO/cpp/lib/macos-arm64"
shasum -a 256 -c SHA256SUMS.txt
shasum -a 256 libork_static.a | cut -d' ' -f1
python3 -c "import json;print(json.load(open('manifest.json'))['archives']['merged']['sha256'])"
```

`shasum -c` 应 5/5 OK；最后两行输出必须相同。

---

## 构建与测试

```bash
cd "$DEMO/cpp"
cmake -B build-merged-macos -S . \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_OSX_ARCHITECTURES=arm64 \
      -DCMAKE_OSX_DEPLOYMENT_TARGET=26.0 \
      -DORK_PLATFORM=macos-arm64
cmake --build build-merged-macos -j 8
ctest --test-dir build-merged-macos --output-on-failure
```

configure 阶段应该看到这几行（用来确认选对了形态）：

    --   payload : merged archive (.../cpp/lib/macos-arm64/libork_static.a)
    --   package : ork-static-sdk-0.2.3-darwin-arm64 — built from 89bf90e5...
    --   plaintext bootstrap: OFF
    --   tls channel        : ON

---

## 两种 bootstrap 模式，别搞混

ADR-0002 起 Host C ABI 是 v2（`OrkHostConfig` 96 B），`bootstrap_security_mode` 留 0
即默认 TLS；本目录的 **0.2.3 正式包**（`plaintext_bootstrap_compiled=false`、
`bootstrap_tls=enabled`）走 TLS 1.3，需要证书与私钥。
`demo_support_c.h::ork_demo_bootstrap_mode()` 读 `manifest.json` 自动选模式，Host 与
Client 同源；`ORK_BOOTSTRAP=tls|plaintext` 可显式覆盖。

| 手头的包 | 默认模式 | 能跑什么 |
| --- | --- | --- |
| 本目录 0.2.3 正式包（来源 `89bf90e5`） | `Tls` | 给测试证书后 `ctest 3/3`、TLS 回显、05/06/07 demo |
| `--allow-plaintext-bootstrap` 打出的 dev-only 包（包 ID 带 `-dev-plaintext`） | `PlaintextDev` | 明文 loopback 联调，全量测试：ctest 3/3 |

`FindOrk.cmake` 的判定顺序是：显式 `-DORK_PLAINTEXT_BOOTSTRAP=ON|OFF` /
`-DORK_HAS_TLS=ON|OFF` → 载荷里的 `manifest.json` → 形态推断。只要把
`manifest.json` 一起放进来就会自动对齐，不用手填。TLS 证书用
`ORK_TLS_CERT` / `ORK_TLS_KEY` / `ORK_TLS_CA` 指定，未设时回落
`$ORK_REPO/build/tls-test-certs/`（`scripts/gen_test_certs.sh` 生成）。

---

## 常见错误

- 宿主链接报 `SSL_*` / `sodium_*` 未定义 → 拿到的是分离库，不是交付包；改用
  `libork_static.a`。
- `ORK_BOOTSTRAP=plaintext` 但链的是正式包 → `ork_host_create` 报
  `PlaintextDevelopment is not compiled into this build`；这是预期，改用 `Tls`
  或换 dev-only 包。开关必须与归档能力一致。
- configure 里 `package : no manifest.json` → 只拷了 `.a`，没拷 `manifest.json`。
  能跑，但看不出这个库是哪次提交打的。
- `missing required architecture arm64` → 拷错了平台的包；macOS 交付包只有 arm64，
  没有 universal。
