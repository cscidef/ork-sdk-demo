# Ork 完整静态 SDK（Windows x86_64）

单一静态库 + 三份 C ABI 头，供 C / C++ / C#（P/Invoke）宿主直接链接；运行期不依赖 ork.dll。

包 ID：ork-static-sdk-0.2.4-windows-x64

## 包内容

    include/ork/sdk/c/ork_abi.h          宿主侧 C ABI
    include/ork/sdk/c/ork_client_abi.h   客户端侧 C ABI
    include/ork/sdk/c/ork_export.h       导出宏（静态消费必须定义 ORK_STATIC）
    lib/ork_static.lib                   单一合并静态库（Ork + 全部第三方静态依赖）
    manifest.json                        本包实测元数据
    SHA256SUMS.txt                       载荷哈希清单
    THIRD-PARTY-NOTICES.md               第三方组件与许可

## 快速接入

**必须定义 ORK_STATIC**：否则 ork_export.h 在 Windows 上展开 __declspec(dllimport)，
静态库里的符号无法解析（LNK2019 / LNK4217）。

    cl /nologo /MD /DORK_STATIC /I include app.c lib\ork_static.lib user32.lib crypt32.lib

C++ 宿主把 app.c 换成 app.cpp（SDK 本体是 C++20 构建，消费侧不需要 C++20）。

CMake 接入：

    add_library(ork_static STATIC IMPORTED)
    set_target_properties(ork_static PROPERTIES
        IMPORTED_LOCATION      "${ORK_SDK}/lib/ork_static.lib"
        INTERFACE_INCLUDE_DIRECTORIES "${ORK_SDK}/include"
        INTERFACE_COMPILE_DEFINITIONS ORK_STATIC)
    target_link_libraries(app PRIVATE ork_static user32.lib crypt32.lib)

运行库必须与消费方一致：本包为 **/MD**（动态 CRT）。消费方若用 /MT 会得到
LNK2038（RuntimeLibrary 不匹配），请统一为 /MD。

系统 .lib 依赖为打包时实测到的**最小**集合（在候选池上逐个摘除重链接得出）：

    user32.lib crypt32.lib

运行期实际加载的系统 DLL（dumpbin /DEPENDENTS 回读）：

- ADVAPI32.dll
- api-ms-win-crt-convert-l1-1-0.dll
- api-ms-win-crt-environment-l1-1-0.dll
- api-ms-win-crt-filesystem-l1-1-0.dll
- api-ms-win-crt-heap-l1-1-0.dll
- api-ms-win-crt-locale-l1-1-0.dll
- api-ms-win-crt-math-l1-1-0.dll
- api-ms-win-crt-runtime-l1-1-0.dll
- api-ms-win-crt-stdio-l1-1-0.dll
- api-ms-win-crt-string-l1-1-0.dll
- api-ms-win-crt-time-l1-1-0.dll
- api-ms-win-crt-utility-l1-1-0.dll
- CRYPT32.dll
- KERNEL32.dll
- MSVCP140.dll
- MSWSOCK.dll
- USER32.dll
- VCRUNTIME140.dll
- VCRUNTIME140_1.dll
- WS2_32.dll

## 规格（均为打包时实测）

| 项 | 值 |
| --- | --- |
| 平台 | windows / x86_64（MSVC x64；非 ARM64 / x86） |
| 构建类型 | Release（CMake generator: Visual Studio 17 2022） |
| 编译器 | 用于 x64 的 Microsoft (R) C/C++ 优化编译器 19.44.35217 版 |
| CRT | /MD（第三方静态库 + 动态运行库） |
| 黑盒 CRT 契约 | cl /MD 编译后 dumpbin /DIRECTIVES 实测 DEFAULTLIB:MSVCRT（无 LIBCMT / MSVCRTD / MSVCPRTD） |
| ABI 版本 | 2（头声明 22 个 C 函数，归档定义 22 个，缺失 0） |
| TLS 通道 | enabled |
| 明文开发模式 | 未编入（ORK_ALLOW_PLAINTEXT_BOOTSTRAP=OFF） |
| 归档 | lib\ork_static.lib，1321 成员 / 110272342 B / sha256=da17fb2c3043f8ad00fe2532dcb83d7a1362ec1637e9e8028fbfa6d36067f6b1 |
| 源 | feat/ork-0.2.4-config-mapping@bca75a9a4fdbfdc44aae95fffad8145749940659（dirty=false） |

## 安全行为（Host 与 Client 两面不同，请分别接入）

### Host C ABI：ork_host_create（include\ork\sdk\c\ork_abi.h）

- OrkHostConfig v2（ADR-0002）提供 bootstrap_security_mode / tls_cert_file / tls_key_file /
  tls_handshake_timeout_ms：0（默认）= TLS 1.3 服务端认证，需提供证书链与私钥（私钥
  DACL owner-only 校验）；缺失即拒绝，无明文回退。
- **破坏性行为变更**：v1 布局（struct_size=64）不再隐式映射明文，按默认 TLS 处理，
  无证书一律创建失败；明文必须显式 v2 + OrkBootstrapSecurity_PlaintextDev。
- 明文开发模式（ORK_ALLOW_PLAINTEXT_BOOTSTRAP=OFF）：未编入。
  该构建下显式 PlaintextDev 会 **fail closed**（返回 OrkErr_InvalidArg 与 ork_last_error()
文本）：明文未编入。TLS 模式可用，但必须提供 tls_cert_file/tls_key_file；无证书的
默认 TLS 与 v1 旧布局一律拒绝（ADR-0002 破坏性变更）。这是预期的安全行为，不是打包
缺陷；仅本机明文联调时才用 -AllowPlaintextBootstrap 重新打包。
- 本包 tls=enabled。该构建已编入 OpenSSL 通道（Bootstrap TLS 可用），但仍需调用方提供 CA / 期望服务端名等参数。

### Client C ABI：ork_client_create（include\ork\sdk\c\ork_client_abi.h）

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

本包已通过：CMake 静态契约（G1 静态宏三态 / G2 C ABI 头 / G3 归档清单）、lib.exe
逐成员 /EXTRACT 解包-重命名-重归档的成员零丢失（逐成员点名解包并核对计数）、
COFF 符号私有化（第三方裸 C 符号改名 orkloc_ 前缀，逐对象记账，导出面只剩 ork_*）、
dumpbin 实测 x64 与 /MD（归档与黑盒 obj 两级）、C ABI 声明闭包、与 Unity
C# 镜像的 ABI parity、/WHOLEARCHIVE 全量链接（无 LNK2005 / LNK4006）、离仓库黑盒
C11 消费工程的编译（显式 /MD）+链接+运行、dumpbin /DEPENDENTS 无 ork.dll 依赖、
SHA256SUMS 回读与 dist 目录白名单。

本包**未**宣称：Production 就绪、TLS 安全性经过审计、跨机连通性、性能指标、静态库
字节级可复现（MSVC lib 可能嵌入对象时间戳，本包只记录 sha256）。这些必须在你的
目标环境里自行验证。

## 限制

- 只交付 Windows x86_64；macOS / Linux / Android 由各自的打包流程产生。
- 归档为一次性合并：目标机无需再安装 libsodium 的静态库。
- 符号私有化（0.2.2）：包内有定义的第三方裸 C 符号（OpenSSL / libsodium / kcp /
  fmt 等）统一改名加 `orkloc_` 前缀（定义与包内引用同步改名，仍为 External，
  跨成员引用照常解析），与宿主自带的 BoringSSL / OpenSSL（例如 gRPC）不再同名，
  同链不产生 LNK2005；下游不能再按原名引用包内第三方符号。C++ mangled 符号、
  编译器内建（__ 开头等）与系统/CRT/WinAPI 导入保持原名，COMDAT（模板/内联）
  折叠语义不变。
- 消费方必须以 /MD 链接；/MT 会 LNK2038。
- 本包仅以 MSVC（VS2022 工具集）实测；其他编译器/工具集未经本包验证。
