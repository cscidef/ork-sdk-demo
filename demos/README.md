# Ork 接口演示集（D1–D7）— 新人从这里入门

> 对 Ork 暴露的 7 组接口各给一个 5 分钟可跑通的最小 demo。每个 demo 的 README 固定四段：接口定位 / 最小调用序列 / 运行与预期 / 常见坑。
> 状态基线：2026-11-27 周末压测环境准备（Host：mac `192.168.12.167:37564`，TLS 1.3，证书 SAN 含 LAN IP）。

| # | 接口面 | Demo | 跑在哪 | 状态（2026-11-27） | 证据 |
|---|---|---|---|---|---|
| D1 | C++ 服务端 SDK `SessionFramework` | `embed_minimal`（`server/`）以 `bootstrap_security: tls` 起 Host | mac | ✅ TLS 1.3 on 0.0.0.0:37564，跨机 Bootstrap 成功 | `server-tls-test/logs/ork.log` |
| D2 | Python 客户端（`python/lib/`，TLS 补丁） | `pytest tests/`（56 项）对远端 TLS Host | macmini | ✅ 56/56，5.1s，跨机 | 本页 §D2 |
| D3 | C ABI（Host 13 + Client 9） | `test_c_abi_host` / `test_c_abi_client`（本仓 `cpp/tests/`）；C#↔C 对齐闸门在主仓 `harmonia_ork/scripts/check_abi_parity.py` | mac | ✅ 22 函数对齐；smoke 55/55 + 52/52 PASS（**ABI 3**，0.2.5 库，2026-12-24 复跑） | `cpp/build-abi3/bin/` 终端输出 |
| D4 | Unity C# Client Runtime | EditMode 测试：TLS 连接 → 双路回显 → 重连 | **mac**（Windows 插件缺 TLS） | ✅ 2 passed（mac Unity 2021.3.45 batchmode，2026-12-24 ABI3 bundle 复跑 2.86s）；❌ Windows fail-closed | [D4-unity-client/](D4-unity-client/README.md) |
| D5 | Unity C# Host Runtime `OrkSession` + EchoServer Sample | Editor 内起 Host 回显 Python 客户端 | mac（Windows 插件不可用） | ⏳ 插件已构建（TLS），待走查会现场演示 | `harmonia_ork/unity/.../Samples~/EchoServer` |
| D6 | C++ 客户端 SDK `OrkClient` | `client_echo_test`（进程内） | mac | ✅ connect/reliable/unreliable/disconnect 全过 | 终端输出 |
| D7 | 网页入口 | Python WebSocket **演示桥**：N 个 Ork 会话 → 浏览器实时 RTT | macmini | ✅ 3 会话，Reliable p50 45ms / Unreliable p50 44ms | [D7-web-bridge/](D7-web-bridge/README.md) · `http://192.168.12.86:8087/` |

## 第 0 步：先搞懂证书（5 分钟）
开发同学常问"客户端生成证书传给服务器吗？"——**不是**。Ork 是标准 TLS 1.3 服务端单向认证：服务器本机放 `server.crt`+`server.key`，客户端只拿 `ca.crt` + `expected_server_name`。
- 科普：`/Volumes/home/AliceGarden/Ork周末压测-20261128/01-证书与TLS/Ork证书到底怎么用.md`
- 自检：同目录 `./check_tls.sh`（四段输出：SAN / 验证 OK / 无 CA 失败 / 名字错失败）

## 一键环境变量（D2 / D7 / 压测 worker 共用）
```bash
export ORK_HOST=192.168.12.167 ORK_PORT=37564 ORK_TLS=1
export ORK_CA_FILE=<path>/server-tls-test/certs/ca.crt   # 私有 CA
export ORK_SERVER_NAME=192.168.12.167                    # 证书 SAN 身份（IP SAN；Unity 用 DNS:ork-test.local）
```
pytest 用 `ORK_TEST_HOST/ORK_TEST_PORT`；Host 地址与证书身份是两件事。

## D2 复现
```bash
cd python && source .venv/bin/activate
ORK_TEST_HOST=192.168.12.167 ORK_TEST_PORT=37564 ORK_TLS=1 ORK_CA_FILE=... pytest tests/ -q   # 56 passed
```

## 覆盖口径
正式覆盖率 **6/7**（D1–D6）+ D7 演示桥；D5 待走查会现场演示后计入。Windows 侧 D4/D5 为交付缺口（UPM 插件未 TLS 化）。
