"""D7 网页入口 —— Python WebSocket 演示桥（TEST / 演示用途，不是正式网关）。

链路：浏览器 ⇄(WebSocket JSON)⇄ 本桥 ⇄(Ork 客户端：TLS 1.3 Bootstrap + KCP Reliable + UDP Unreliable)⇄ Ork Host

桥内为每个「虚拟观众」开一个 Ork 会话，按 10Hz 发 ORKBENCH1 ping（Host 唯一回显路径），
收到回显后计算 RTT，每 500ms 把统计广播给所有浏览器。
"""
import asyncio, json, os, struct, sys, time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "python"))
from lib.ork_client_session import OrkClientSession  # noqa: E402

HOST = os.environ.get("ORK_HOST", "192.168.12.167")
PORT = int(os.environ.get("ORK_PORT", "37564"))
SESSIONS = int(os.environ.get("ORK_BRIDGE_SESSIONS", "3"))
PING_HZ = float(os.environ.get("ORK_BRIDGE_PING_HZ", "10"))
# 存活判定：连续这么多秒没有收到任何回显，就认为链路已断（Host 重启 / 网络断）。
# 0.2.3 的演示桥只在 ping 抛异常时才翻 connected，Host 重启后旧会话的
# connection_id 在新 Host 里不存在，桥却照旧每 100ms 往那里发包 —— Host 侧
# 每分钟刷 ~800 条 "Invalid KCP payload / invalid endpoint"，日志 11 MB/小时。
STALE_S = float(os.environ.get("ORK_BRIDGE_STALE_S", "5"))
PENDING_CAP = int(os.environ.get("ORK_BRIDGE_PENDING_CAP", "500"))
BENCH = b"ORKBENCH1"

class Viewer:
    def __init__(self, idx: int):
        self.idx = idx; self.s = OrkClientSession(HOST, PORT, f"web-bridge-{idx}")
        self.rel = {}; self.unrel = {}; self.rel_rtt = []; self.unrel_rtt = []; self.connected = False
        self.last_echo = 0.0
    def connect(self):
        self.s.connect(); self.connected = True
        self.last_echo = time.monotonic()   # 给一个宽限期，避免刚连上就被判死
    def close(self):
        self.connected = False
        try: self.s.close()
        except Exception: pass
        self.rel.clear(); self.unrel.clear()
    def ping(self, seq: int):
        now = time.perf_counter_ns()
        payload = BENCH + struct.pack("<q", seq) + struct.pack("<q", now)
        # 偶数 seq 走 Reliable(KCP)，奇数走 Unreliable(UDP)，两路各 5Hz
        if seq % 2 == 0: self.s.send_rudp(payload); self.rel[seq] = now
        else: self.s.send_udp(payload); self.unrel[seq] = now
        # 丢包/断链时 pending 会无限增长，设上限（只保留最近的一批）
        for d in (self.rel, self.unrel):
            while len(d) > PENDING_CAP:
                d.pop(next(iter(d)))
    def pump(self):
        # lib 的 drain_bench_* 返回 [(seq, send_time_ns), ...]（已解析），直接按 seq 对账
        self.s.pump_rudp()
        for seq, _ts in self.s.drain_bench_rudp():
            self._hit(seq, self.rel, self.rel_rtt)
        for seq, _ts in self.s.drain_bench_udp():
            self._hit(seq, self.unrel, self.unrel_rtt)
    def _hit(self, seq, pending, out):
        t0 = pending.pop(seq, None)
        if t0 is not None:
            out.append((time.perf_counter_ns() - t0) / 1e6)
            self.last_echo = time.monotonic()   # 有回显 = 链路活着
    def stats(self):
        def pct(a, p):
            if not a: return None
            b = sorted(a[-200:]); return round(b[min(len(b)-1, int(len(b)*p))], 2)
        return {"id": self.idx, "connected": self.connected,
                "reliable": {"sent": len(self.rel_rtt) + len(self.rel), "rtt_p50_ms": pct(self.rel_rtt, .5), "rtt_p95_ms": pct(self.rel_rtt, .95)},
                "unreliable": {"sent": len(self.unrel_rtt) + len(self.unrel), "rtt_p50_ms": pct(self.unrel_rtt, .5), "rtt_p95_ms": pct(self.unrel_rtt, .95)}}

INDEX = (Path(__file__).parent / "index.html").read_text()

async def orchestrate(clients):
    viewers = [Viewer(i) for i in range(SESSIONS)]
    for v in viewers:
        try: v.connect()
        except Exception as e: print(f"[bridge] viewer {v.idx} connect failed: {e}", flush=True)
    seq, last_ping, last_bcast, last_reconnect = 0, 0.0, 0.0, 0.0
    while True:
        now = time.monotonic()
        if now - last_ping >= 1 / PING_HZ:
            for v in viewers:
                if v.connected:
                    try: v.ping(seq)
                    except Exception as e: print(f"[bridge] viewer {v.idx} ping error: {type(e).__name__}: {e}", flush=True); v.connected = False
            seq += 1; last_ping = now
        for v in viewers:
            if v.connected:
                try: v.pump()
                except Exception as e:   # 单个 viewer 出错不能带崩整个桥
                    print(f"[bridge] viewer {v.idx} pump error: {type(e).__name__}: {e}", flush=True)
                    v.close()
        # 存活判定：超过 STALE_S 没有回显 → 关闭会话。关键是 close() 会关掉
        # UDP/TCP socket，停止继续向已失效的 connection_id 发包。
        for v in viewers:
            if v.connected and now - v.last_echo > STALE_S:
                print(f"[bridge] viewer {v.idx} 无回显 {now - v.last_echo:.1f}s（>{STALE_S}s），判定断开并关闭会话", flush=True)
                v.close()
        # 断开的会话每 2s 重连一次（演示桥容错）
        if now - last_reconnect >= 2.0:
            for v in viewers:
                if not v.connected:
                    try:
                        v.close()
                        v.s = OrkClientSession(HOST, PORT, f"web-bridge-{v.idx}"); v.connect()
                        print(f"[bridge] viewer {v.idx} reconnected", flush=True)
                    except Exception as e: print(f"[bridge] viewer {v.idx} reconnect failed: {type(e).__name__}: {e}", flush=True)
            last_reconnect = now
        if now - last_bcast >= 0.5 and clients:
            msg = json.dumps({"t": int(time.time()), "host": HOST, "port": PORT, "tls": os.environ.get("ORK_TLS") == "1",
                              "note": "DEMO BRIDGE — not a production gateway", "viewers": [v.stats() for v in viewers]})
            await asyncio.gather(*(c.send_str(msg) for c in list(clients)), return_exceptions=True)
            last_bcast = now
        await asyncio.sleep(0.02)

async def ws_handler(request):
    ws = web.WebSocketResponse(); await ws.prepare(request)
    request.app["clients"].add(ws)
    try:
        async for _ in ws: pass
    finally:
        request.app["clients"].discard(ws)
    return ws

from aiohttp import web
def main():
    app = web.Application(); app["clients"] = set()
    app.router.add_get("/", lambda r: web.Response(text=INDEX, content_type="text/html"))
    app.router.add_get("/ws", ws_handler)
    async def on_start(app): asyncio.get_event_loop().create_task(orchestrate(app["clients"]))
    app.on_startup.append(on_start)
    port = int(os.environ.get("BRIDGE_PORT", "8087"))
    print(f"[bridge] demo bridge on http://0.0.0.0:{port}  -> ork {HOST}:{PORT} tls={os.environ.get('ORK_TLS')=='1'}", flush=True)
    web.run_app(app, port=port, print=None)

if __name__ == "__main__":
    main()
