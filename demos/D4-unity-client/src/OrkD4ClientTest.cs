using System;
using System.Text;
using System.Threading;
using NUnit.Framework;
using UnityEngine;
using FaiLink.Ork;

namespace OrkWeekend.Tests
{
    /// <summary>
    /// D4：Unity C# Client Runtime (OrkClientSession) → mac TLS Host
    /// 流程：Connect(TLS 1.3) → Bootstrap → UDP Handshake → KCP
    ///       → Reliable 回显 → Unreliable 回显 → Disconnect → 重连一次
    /// 无人值守：EditMode 测试，DispatchToMainThread=false，在测试线程同步 pump。
    /// </summary>
    public class OrkD4ClientTest
    {
        private const string Host = "192.168.12.167";
        private const ushort Port = 37564;                       // embed_minimal: TCP/UDP 同端口
        private const string ServerName = "ork-test.local";       // 证书 SAN 的 DNS 名（不是连接地址）
        private const string CaFile = "/Users/jonathan/hadoWorld/HADO-PROJ/ork-sdk-demo/server-tls-test/certs/ca.crt";

        private static OrkClientSession MakeClient(State s)
        {
            var config = OrkClientConfig.Default();
            config.host = OrkClientConfig.AllocHost(Host);
            config.tcp_port = Port;
            config.udp_port = Port;
            config.connect_timeout_ms = 8000;
            config.tls_expected_server_name = ServerName;
            config.tls_ca_file = CaFile;
            config.tls_use_system_trust_store = -1;              // 只信任私有 CA
            var c = new OrkClientSession(config);
            OrkClientConfig.FreeHost(config.host);
            c.DispatchToMainThread = false;                       // 同步派发，便于测试线程 pump
            c.OnConnected    += id => { s.Connected = true; s.ConnId = id; Debug.Log("[D4] OnConnected id=" + id); };
            c.OnDisconnected += reason => { s.Disconnected = true; s.Reason = reason.ToString(); Debug.Log("[D4] OnDisconnected " + reason); };
            c.OnPayload      += (id, data, ch) => { s.Echoes.Enqueue(BenchKey(data)); Debug.Log("[D4] OnPayload ch=" + ch + " len=" + data.Length); };
            return c;
        }

        private sealed class State
        {
            public volatile bool Connected, Disconnected;
            public uint ConnId;
            public string Reason = "";
            public readonly System.Collections.Concurrent.ConcurrentQueue<string> Echoes = new();
        }

        private static bool PumpUntil(OrkClientSession c, Func<bool> cond, int timeoutMs)
        {
            var sw = System.Diagnostics.Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < timeoutMs)
            {
                c.PumpOnce();
                if (cond()) return true;
                Thread.Sleep(10);
            }
            return false;
        }

        [Test]
        public void D4a_TlsConnect_ReliableEcho_Disconnect_Reconnect()
        {
            var s = new State();
            using (var c = MakeClient(s))
            {
                c.Connect();
                Assert.IsTrue(PumpUntil(c, () => s.Connected || s.Disconnected, 10000), "connect timeout");
                Assert.IsTrue(s.Connected, "connect failed: " + s.Reason);
                Assert.Greater(c.ConnectionId, 0u);
                Assert.AreEqual(OrkClientState.Connected, c.State);

                Thread.Sleep(200);
                var r1 = c.Send(Bench(201), OrkChannel.Reliable);
                Assert.AreEqual(OrkSendResult.Ok, r1, "send reliable");
                Assert.IsTrue(PumpUntil(c, () => !s.Echoes.IsEmpty, 5000), "reliable echo timeout");
                Assert.AreEqual("BENCH:201", Dequeue(s));

                c.Disconnect();
                Assert.IsTrue(PumpUntil(c, () => s.Disconnected, 5000), "disconnect not observed");
                Assert.AreEqual(OrkClientState.Disconnected, c.State);

                s.Connected = false; s.Disconnected = false;
                c.Connect();
                Assert.IsTrue(PumpUntil(c, () => s.Connected || s.Disconnected, 10000), "reconnect timeout");
                Assert.IsTrue(s.Connected, "reconnect failed: " + s.Reason);
                Thread.Sleep(200);
                Assert.AreEqual(OrkSendResult.Ok, c.Send(Bench(202), OrkChannel.Reliable));
                Assert.IsTrue(PumpUntil(c, () => !s.Echoes.IsEmpty, 5000), "echo after reconnect timeout");
                Assert.AreEqual("BENCH:202", Dequeue(s));
                c.Disconnect();
            }
            Debug.Log("[D4a] PASS: tls connect + reliable echo + reconnect");
        }

        [Test]
        public void D4b_UnreliableEcho_ObserveSessionDrop()
        {
            var s = new State();
            using (var c = MakeClient(s))
            {
                c.Connect();
                Assert.IsTrue(PumpUntil(c, () => s.Connected || s.Disconnected, 10000), "connect timeout");
                Assert.IsTrue(s.Connected, "connect failed: " + s.Reason);
                Thread.Sleep(200);
                var r2 = c.Send(Bench(301), OrkChannel.Unreliable);
                Assert.AreEqual(OrkSendResult.Ok, r2, "send unreliable");
                Assert.IsTrue(PumpUntil(c, () => !s.Echoes.IsEmpty, 5000), "unreliable echo timeout");
                Assert.AreEqual("BENCH:301", Dequeue(s));
                Debug.Log("[D4b] unreliable echo received");
                // 观测项：2026-11-27 发现 Unreliable 回显后会话随即掉线（client reason=Kicked，server 侧 TCP stream truncated）
                PumpUntil(c, () => s.Disconnected, 2000);
                Debug.Log("[D4b] session after unreliable echo: " + (s.Disconnected ? "DROPPED reason=" + s.Reason : "still connected"));
                if (!s.Disconnected) c.Disconnect();
            }
        }

        private static string Dequeue(State s) { s.Echoes.TryDequeue(out var v); return v; }

        // Host 唯一回显路径：ORKBENCH1 opaque 帧 = "ORKBENCH1"(9B) + seq(8B LE) + send_time_ns(8B LE) = 25B
        private static byte[] Bench(int seq)
        {
            var b = new byte[25];
            Encoding.ASCII.GetBytes("ORKBENCH1", 0, 9, b, 0);
            BitConverter.GetBytes((long)seq).CopyTo(b, 9);
            BitConverter.GetBytes(System.Diagnostics.Stopwatch.GetTimestamp()).CopyTo(b, 17);
            return b;
        }
        private static string BenchKey(byte[] d)
        {
            if (d == null || d.Length != 25 || Encoding.ASCII.GetString(d, 0, 9) != "ORKBENCH1") return "NOT-BENCH:" + (d == null ? "null" : d.Length + "B");
            return "BENCH:" + BitConverter.ToInt64(d, 9);
        }
    }
}
