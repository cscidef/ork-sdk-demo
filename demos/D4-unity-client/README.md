# D4 · Unity C# Client Runtime（OrkClientSession）

> 2026-12-24 复跑：**macOS（TLS 1.3，ABI 3 bundle）2/2 Passed**（2.86s）。注意 UPM 0.3.5 早期 tarball 未内嵌 mac bundle，会回退加载旧 ABI 2 插件报 OrkAbiMismatchException；2026-12-24 重打的 tarball（sha fe457810…）已同时内嵌 ABI 3 mac bundle + Win x64 dll。Windows 历史 0.3.3 包无 TLS 后端的问题见 ④；0.3.5 dll 静态核验已含 TLS 1.3 后端，Windows 实机复跑待安排。

## ① 接口定位
`OrkApiReference.md` 分组 6：`OrkClientSession` / `OrkClientConfig` / `OrkClientCallbacks`（底层经分组 7 的 9 个 `ork_client_*` C ABI）。

## ② 最小调用序列
```csharp
var config = OrkClientConfig.Default();
config.host = OrkClientConfig.AllocHost("192.168.12.167");
config.tcp_port = 37564; config.udp_port = 37564;        // embed_minimal 同端口
config.tls_expected_server_name = "ork-test.local";      // 证书 SAN 的 DNS 名，不是连接地址
config.tls_ca_file = "<...>/server-tls-test/certs/ca.crt";
config.tls_use_system_trust_store = -1;                  // 只信任私有 CA
var c = new OrkClientSession(config); OrkClientConfig.FreeHost(config.host);
c.OnConnected += id => ...; c.OnPayload += (id, data, ch) => ...; c.OnDisconnected += r => ...;
c.Connect();                                               // TLS → Bootstrap V2 → UDP Handshake V2 → KCP
while (...) c.PumpOnce();                                  // 每帧/每 10ms 驱动
c.Send(payload, OrkChannel.Reliable);                      // payload 须是 Host 认的格式（ORKBENCH1 25B）
c.Disconnect(); c.Connect();                               // 断开后同一会话可重连
```

## ③ 运行与预期
```bash
./run/run_mac.sh            # Unity 2021.3.45 batchmode；结果见 expected.results.xml（2 passed）
```
日志关键行：`TLS 1.3 handshake ok` → `Bootstrap conn=N encryption=on` → `KCP session created` → `OnConnected` → `OnPayload ch=Reliable/Unreliable len=25`。

## ④ 常见坑
- **Windows 旧 0.3.3 UPM 包的 `ork.dll`（2026-11-19）既无 TLS 也无明文后端**（`ORK_HAVE_TLS undefined`），`bootstrap_security_mode=Tls` 直接 fail-closed。**0.3.5（ABI 3）dll 已含 TLS 1.3 后端与 ConnectFailed=8**（静态核验），Windows 实机 D4/D5 复跑尚未执行，不能据此宣称 Windows 正式可用。
- Host（embed_minimal）**只回显 25B `ORKBENCH1` 帧**（`"ORKBENCH1"+seq(8 LE)+ts(8 LE)`），其他字节按 proto 解析失败即丢 → 裸文本不会回显。
- `tcp_port`/`udp_port` 默认 9400/9401，对 embed_minimal 必须都设为同一端口。
- `OrkDisconnectReason`（ABI 3）：PeerClosed=0, Idle=1, Kicked=2…，末尾追加 **ConnectFailed=8**（初次连接失败专用，区分「从未连上」与「连上后断开」）。
- 客户端关闭 TCP 未发 TLS close_notify，服务端记一条 `TCP connection read error: stream truncated` warning（非致命）。
- batchmode 下 Unity 跑完 `-runTests` 可能不自动退出，需外部结束进程（结果 XML 已写出）。
