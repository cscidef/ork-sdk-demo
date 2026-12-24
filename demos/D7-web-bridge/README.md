# D7 · 网页入口（Python WebSocket 演示桥）

> **这是演示桥，不是正式网关。** 目的：证明 Ork 的 Reliable/Unreliable 数据流可以经一个轻量桥接层实时推到浏览器。
> 对应接口面：Python 客户端（`ork-sdk-demo/python/lib/`，TLS 1.3 Bootstrap）+ Host 唯一回显路径 ORKBENCH1。

## ① 接口定位
- `OrkClientSession.connect()` → TCP Bootstrap（TLS）→ UDP Handshake V2 → KCP
- `send_rudp()` / `send_udp()` → 25B ORKBENCH1 帧 → `drain_bench_rudp()` / `drain_bench_udp()` 收回显
- 桥内每个「虚拟观众」= 一个独立 Ork 会话（默认 3 个），10Hz ping

## ② 运行
```bash
cd ork-sdk-demo/demos/D7-web-bridge
../../python/.venv/bin/pip install -r ../../python/requirements.txt   # 一次性（含 aiohttp）
./run.sh                                        # 默认 http://0.0.0.0:8087
```
浏览器打开 `http://<macmini IP>:8087/`。环境变量：`ORK_HOST` `ORK_PORT` `ORK_TLS` `ORK_CA_FILE` `ORK_SERVER_NAME` `ORK_BRIDGE_SESSIONS` `ORK_BRIDGE_PING_HZ` `BRIDGE_PORT`。

## ③ 预期输出
页面顶部显示 `Ork Host 192.168.12.167:37564 · TLS 1.3 ✓ · N 个 Ork 会话`，每张卡片显示 Reliable/Unreliable 的 p50/p95 RTT 与走势图。

## ④ 常见坑
- 桥所在机器必须信任 Host 的私有 CA（`ORK_CA_FILE`），`ORK_SERVER_NAME` 要与证书 SAN 匹配
- Host 只回显 ORKBENCH1 帧；其他字节按 proto 解析失败即丢
- 不要把本桥当生产网关：无鉴权、无房间、无背压
