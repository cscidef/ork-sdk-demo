# Ork 完整静态 SDK（macOS arm64）

单一静态归档 + 三份 C ABI 头，供 C / C++ / C#（P/Invoke）宿主直接链接。
包 ID：ork-static-sdk-0.2.5-darwin-arm64-debug

## 包内容

    include/ork/sdk/c/ork_abi.h          宿主侧 C ABI
    include/ork/sdk/c/ork_client_abi.h   客户端侧 C ABI
    include/ork/sdk/c/ork_export.h       导出宏（静态消费无需定义任何宏）
    lib/libork_static.a                 单一合并归档（ork 自身 + 全部第三方静态依赖）
    manifest.json                       本包实测元数据
    SHA256SUMS.txt                      载荷哈希清单（含 manifest.json）
    THIRD-PARTY-NOTICES.md              第三方组件与许可
    README.md                           本文件

包内共 8 个文件（3 头 + 1 归档 + 4 元数据），无符号链接、无额外平台目录。

## 快速接入

    cc  -std=c11 -I include app.c   -L lib -lork_static -lc++
    c++ -std=c++20 -I include app.cpp -L lib -lork_static -lc++

系统依赖为打包时实测到的**最小**集合（在候选池上逐个摘除重链 + otool -L 回读）：

    -lc++

运行时实际加载的动态库：

- /usr/lib/libSystem.B.dylib
- /usr/lib/libc++.1.dylib

## 规格（均为打包时实测）

| 项 | 值 |
| --- | --- |
| 平台 | darwin / arm64（单架构，非 universal） |
| 最低 macOS | 26.0（各成员 minos 最大值；分布 26.0:1） |
| 构建类型 | Debug（CMake generator: Unix Makefiles；Debug 为调试构建配置，TLS ON、明文 OFF 与 Release 相同） |
| 编译器 | clang version 21.0.0 (clang-2100.5.3.3) |
| ABI 版本 | 3（归档内已定义的 ork_* C 函数 22 个） |
| Bootstrap 通道 | enabled（OpenSSL 3.6.3 静态合并） |
| 明文开发模式 | 未编入（ORK_ALLOW_PLAINTEXT_BOOTSTRAP=OFF） |
| 源 | feat/ork-0.2.4-config-mapping@263877ab57fbffc80817a67595f54e0223b72b16（dirty=true） |

## 安全行为（Host 与 Client 两面不同，请分别接入）

### Host C ABI：ork_host_create（include/ork/sdk/c/ork_abi.h）

- OrkHostConfig v2（ADR-0002）提供 bootstrap_security_mode / tls_cert_file / tls_key_file /
  tls_handshake_timeout_ms：0（默认）= TLS 1.3 服务端认证，需提供证书链与私钥（私钥
  owner-only 权限校验）；缺失即拒绝，无明文回退。
- **破坏性行为变更**：v1 布局（struct_size=64）不再隐式映射明文，按默认 TLS 处理，
  无证书一律创建失败；明文必须显式 v2 + OrkBootstrapSecurity_PlaintextDev。
- 明文开发模式（ORK_ALLOW_PLAINTEXT_BOOTSTRAP=OFF）：未编入。
  该构建下显式 PlaintextDev 会 **fail closed**（返回 OrkErr_InvalidArg 与
  ork_last_error() 文本）：明文未编入。TLS 模式可用，但必须提供 tls_cert_file/tls_key_file；
  无证书的默认 TLS 与 v1 旧布局一律拒绝（ADR-0002 破坏性变更）。这是预期的安全行为，不是打包缺陷。

### Client C ABI：ork_client_create（include/ork/sdk/c/ork_client_abi.h）

- 默认 TLS 1.3 服务端认证：bootstrap_security_mode 为 0（或 v1 调用方未填该字段）即取
  默认 TLS；TLS 模式下 tls_expected_server_name 必填（同时用于 SNI 与 SAN/hostname
  校验），留空即在连接阶段 fail closed，没有明文回退。
- TLS 可配置项：tls_ca_file（私有 CA 的 PEM 路径，留空则只用系统信任库）、
  tls_expected_server_name、tls_use_system_trust_store（0=默认启用 / 1=启用 / -1=禁用）、
  tls_handshake_timeout_ms（0 → 5000，超时即断开）。
- 明文（PlaintextDevelopment）同样只在本包明文选项为 ON 的开发构建中可用，且客户端
  目标强制回环；不是生产模式。
- 本包 Bootstrap TLS 通道状态：enabled（取自清单 # tls= 行）。该值为 disabled 时
  Client 面同样建立不了 TLS 连接，不会静默降级为明文。

## 验收边界（不夸大）

本包已通过：构建契约检查（静态宏三态 / C ABI 头 / 归档清单）、libtool 合并成员
零丢失与索引有效、符号私有化全局面白名单校验、-force_load 全量链接、最小 C11
黑盒消费工程运行、C ABI 与 Unity C# 镜像 parity、dist 回读哈希与目录白名单。

本包**未**宣称：Production 就绪、TLS 配置正确性或安全性经过审计、跨机连通性、
性能指标。这些必须在你的目标环境里自行验证。

## 限制

- 只交付 macOS arm64；x86_64、Windows、Linux、Android 由各自的打包流程产生。
- 归档为一次性合并，目标机无需再安装 libsodium / OpenSSL 的静态库。
- 符号私有化（0.2.2）：归档为单成员预链接对象，仅导出 22 个 ork_* C ABI
  符号；OpenSSL / libsodium / kcp / fmt 等第三方符号全部局部化，可与宿主自带的
  BoringSSL / OpenSSL（例如 gRPC）同链而不产生 duplicate symbol。代价是链接时
  整对象进入下游二进制（无法按需只拉个别成员），且下游不能再引用包内第三方符号。
- 本包最低系统（minos）上限固定为 26.0：打包器按该值显式 configure，
  并逐成员回读合并归档的 minos；任一成员缺失或高于该值即拒绝出包（本包实测最大值 26.0）。
