<div align="center">

# Ork SDK Demo

**Encrypted, low-latency network transport with reliable + unreliable channels — runnable end to end.**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Server](https://img.shields.io/badge/server-macOS%20arm64-blue)
![Python](https://img.shields.io/badge/python-56%20tests%20passing-brightgreen)
![C%2FC%2B%2B](https://img.shields.io/badge/c%2Fc%2B%2B-136%20checks%20passing-brightgreen)

<!--
CI badge placeholder — wire these up when the pipeline lands:
[![CI](https://github.com/<org>/ork-sdk-demo/actions/workflows/ci.yml/badge.svg)](https://github.com/<org>/ork-sdk-demo/actions/workflows/ci.yml)
-->

</div>

---

## What is Ork

**Ork** is a pure transport SDK: it moves opaque bytes between a game client and a game
host, and deliberately knows nothing about your game logic. There are no protobuf
schemas to share, no room/session semantics, no gameplay types — just a byte pipe with
strong delivery and security guarantees.

What you get on that pipe:

| Capability | Detail |
|---|---|
| **Bootstrap** | TCP handshake (Bootstrap V2, 109 B) issues the session credential |
| **Reliable channel** | UDP carried over **KCP** — ordered, retransmitting, ARQ-backed |
| **Unreliable channel** | Raw UDP — unordered, no retransmit, lowest latency |
| **Encryption** | **ChaCha20-Poly1305-IETF** AEAD on the data channel, with replay + tamper rejection |
| **Handshake** | UDP Handshake V2 (42 B) authenticates the data channel before any payload flows |
| **Interface** | Stable **C ABI** (22 exported functions) plus native **C++20** and **Python** surfaces |

Both channels share **one port**: the TCP bootstrap listener and the UDP/KCP data socket
bind to the same port number (different protocols, so no conflict).

This repository is the **demo and integration-test companion** to the Ork engine. It ships
a prebuilt, self-contained demo server and complete client suites in Python and C/C++.

---

## Architecture

```
   CLIENT SIDE                                            SERVER SIDE
  ┌──────────────────────────┐                          ┌──────────────────────────┐
  │      Your Game App       │                          │   Your Game Host Logic   │
  └────────────┬─────────────┘                          └────────────▲─────────────┘
               │  opaque bytes                                       │  opaque bytes
  ┌────────────▼─────────────────────────────┐   ┌───────────────────┴──────────────┐
  │              Ork Client SDK              │   │           Ork Host SDK           │
  │                                          │   │                                  │
  │   Python   │  C ABI  │  C++20  │  C#/Go  │   │   C ABI (13 fn)  │  C++20        │
  │  ctypes    │  9 fn   │ OrkClient│ planned │   │   SessionFramework│  embed_minimal│
  └────────────┬─────────────────────────────┘   └───────────────────▲──────────────┘
               │                                                     │
               │   1. TCP  ── Bootstrap V2 (109 B) ───────────────►  │
               │   2. UDP  ── Handshake V2 (42 B) ────────────────►  │
               │   3. UDP  ══ KCP reliable  ══ ChaCha20-Poly1305 ══► │
               │   4. UDP  ── raw unreliable ─ ChaCha20-Poly1305 ──► │
               │              (same port, default 9400)              │
        ┌──────▼──────────────────────────────────────────────────── ┴──────┐
        │                        N E T W O R K                              │
        └───────────────────────────────────────────────────────────────────┘
```

The demo server in [`server/`](server/) is `embed_minimal` — the smallest real Ork host,
packaged self-contained so it runs on a clean machine with no Homebrew or SDK installs.

---

## Platform Support

| Platform | Server | Python Client | C/C++ Client |
|----------|--------|---------------|--------------|
| **macOS arm64** | ✅ Available | ✅ Available | ✅ Available |
| **Linux x64** | 🚧 Planned | ✅ Ready\* | ✅ Ready\* |
| **Windows x64** | 🚧 Planned | ✅ Ready\* | ✅ Available (dev package) |

Go and .NET bindings are not published here — this repository ships the Python and C/C++
surfaces only. The Unity C# runtime lives in `harmonia_ork/unity/com.fai-link.ork/`;
its current UPM package `com.fai-link.ork` **0.3.5** (C ABI 3) is also mirrored here
under [`unity/`](unity/) (formal `Tls` + debug `PlaintextDev` tarballs).

中文快速下载说明见 [`README-CN.md`](README-CN.md)。

\* The **client** code is fully cross-platform. Running it on Linux/Windows only needs a
server binary for that platform — drop it into `server/linux-x64/` or `server/windows-x64/`
— plus the delivery payload for that triplet under `cpp/lib/<os>-<arch>/`. See
[`server/linux-x64/README.md`](server/linux-x64/README.md) and
[`server/windows-x64/README.md`](server/windows-x64/README.md).

**Current delivery payload: native `0.2.5`, C ABI `3`, TLS ON / plaintext OFF.**
All four C/C++ static packages are committed here, Release and Debug for both platforms:

| Directory | Configuration | Library | SHA256 (first 12) |
|---|---|---|---|
| `cpp/lib/macos-arm64/` | macOS arm64 Release | `libork_static.a` | `792637f9275f` |
| `cpp/lib/macos-arm64-debug/` | macOS arm64 Debug | `libork_static.a` | `fc94ff12936a` |
| `cpp/lib/windows-x64/` | Windows x64 Release `/MD` | `ork_static.lib` (via `.gz`) | `9d99e7c88bad` |
| `cpp/lib/windows-x64-debug/` | Windows x64 Debug `/MDd` | `ork_static.lib` (via `.gz`) | `6ac599721331` |

Windows `ork_static.lib` is 109 MB / 136 MB, above GitHub's 100 MB per-file limit, so it
is committed as `ork_static.lib.gz` (28 MB / 30 MB). After cloning, run the one-shot
restore + verify script (extracts the Windows libraries and checks every payload against
its `manifest.json` `archives.merged.sha256` and `SHA256SUMS.txt`):

```bash
bash scripts/install_libs.sh                        # macOS / Linux / Git Bash
powershell -ExecutionPolicy Bypass -File scripts/install_libs.ps1   # Windows
```

`cpp/include/ork/sdk/c/` carries the three C ABI headers (`ORK_ABI_VERSION = 3`);
`unity/` carries the UPM `0.3.5` formal (`Tls`) and `0.3.5-debug.1` (`PlaintextDev`)
tarballs. The old `0.2.3` / `0.2.4` (ABI 1 / 2) payloads are historical — do not mix
their headers or libraries with ABI 3. Details and hashes:
[`cpp/lib/windows-x64/README.md`](cpp/lib/windows-x64/README.md) and
[`README-CN.md`](README-CN.md).

`cpp/cmake/FindOrk.cmake` probes the **merged delivery archive** first
(`libork_static.a` / `ork_static.lib`). It also adds `ORK_STATIC` to the
consumer's compile definitions, which is what makes the C ABI headers declare plain extern
symbols instead of `__declspec(dllimport)` when linking a static `.lib` — omit it and every
call fails at link time with `LNK2019`.

The merged archive is the **only** delivery form: OpenSSL, libsodium, KCP and fmt are
already inside it, so the only external requirement left is OpenSSL **headers** for C++
consumers that include `<asio/ssl.hpp>` — pure C consumers need nothing. The old split
layout (`libork_core.a` + `libork_platform.a` + per-dependency archives) has been removed
together with the C++ SDK sources; `FindOrk.cmake` fails loudly instead of falling back.
The MSVC runtime must stay at `/MD` (default); `/MT` collides with the archives and fails
with `LNK2038`.

Platform detection lives in [`server/start.sh`](server/start.sh): it maps `uname -s` /
`uname -m` onto the matching `server/<platform>/` directory and exits with a clear error
on anything unsupported.

---

## Quick Start (macOS arm64)

### Prerequisites

| Requirement | Version | Needed for |
|---|---|---|
| macOS | **26.0+** (the archive's `minos` floor) | everything |
| Python | 3.10+ | Python demos & tests |
| CMake | 3.20+ | C/C++ demos & tests |
| C/C++ compiler | C11 + C++20 (AppleClang 15+) | C/C++ demos, Python KCP bridge |
| OpenSSL | 3.x **headers** (`brew install openssl@3`) | C++ demos include `<asio/ssl.hpp>`; the implementation is already inside the archive |
| libsodium | **not needed** (already inside `libork_static.a`) | only the split fallback layout needs `brew install libsodium` |

`libork_static.a` is the **single-library delivery form**: the OpenSSL 3.x and libsodium
implementations are already merged into the archive, so consumers neither install nor link
those two libraries — in the merged layout `FindOrk.cmake` does not even probe for them.

### Four commands to a working echo

```bash
git clone <this-repo> ork-sdk-demo && cd ork-sdk-demo

make setup                                    # venv + deps + KCP bridge + offline self-check
make server-start                             # embed_minimal listening on 9400
cd python && .venv/bin/python demos/01_echo/client.py
```

Expected: the client bootstraps over TCP, handshakes over UDP, then echoes a 25-byte
`ORKBENCH1` probe on **both** the reliable (KCP) and unreliable (UDP) channels, and exits `0`.

```bash
cd .. && make server-stop                     # done — shut the server down
```

> The Python test suite manages the server itself (`python/tests/conftest.py` starts it,
> reuses it if the port is already listening, and stops it afterwards), so `make test`
> works without a manual `server-start`.

---

## Repository Structure

```
ork-sdk-demo/
├── README.md                  ← you are here
├── Makefile                   setup / server-start / server-stop / test / demo-echo / clean
├── LICENSE                    MIT
│
├── server/                    prebuilt demo host (embed_minimal)
│   ├── macos-arm64/             bin/ + lib/ + bundle/ — self-contained, no Homebrew needed
│   ├── linux-x64/               placeholder + porting notes
│   ├── windows-x64/             placeholder + porting notes
│   ├── config/                  demo YAML config (bootstrap_security: plaintext_dev)
│   ├── start.sh  stop.sh        background launch / graceful stop (PID + log files)
│   └── README.md
│
├── python/                    Python client suite — 6 demos, 56 tests
│   ├── lib/                     ork_frame / ork_cipher / ork_client_session / kcp bridge
│   ├── demos/01..06/            each with its own README + runnable client.py
│   ├── tests/                   pytest: 2 offline + 5 online (auto start/stop server)
│   ├── testdata/                payload vectors + frozen golden hex (C++-aligned)
│   ├── setup.sh                 one-shot: venv → deps → KCP bridge → offline self-check
│   └── README.md
│
├── cpp/                       C client suite — 5 demos, 3 CTest binaries
│   ├── include/ork/sdk/c/       the only public headers: ork_abi.h / ork_client_abi.h / ork_export.h
│   ├── include/SHA256SUMS.txt   header hashes
│   ├── lib/macos-arm64/         0.2.5 / ABI 3 Release: libork_static.a + manifest + SHA256SUMS
│   ├── lib/macos-arm64-debug/   0.2.5 / ABI 3 Debug:   libork_static.a + manifest + SHA256SUMS
│   ├── lib/windows-x64/         0.2.5 / ABI 3 Release: ork_static.lib.gz + manifest + SHA256SUMS
│   ├── lib/windows-x64-debug/   0.2.5 / ABI 3 Debug:   ork_static.lib.gz + manifest + SHA256SUMS
│   ├── ../unity/                UPM 0.3.5 formal (Tls) + 0.3.5-debug.1 (PlaintextDev)
│   ├── thirdparty/include/      vendored header-only deps (asio, fmt, spdlog, ikcp, …)
│   ├── cmake/FindOrk.cmake      assembles the payload into the Ork::Core imported target
│   ├── demos/01,02,05,06,07/    each with main.c + CMakeLists.txt + README.md
│   ├── tests/                   test_c_abi_host / test_c_abi_client / test_c_roundtrip
│   └── README.md
│
├── demos/                     D1–D7 interface demo index (README + D4 Unity / D7 web bridge)
├── stress/                    load-test toolkit (server/client packages + coordinator)
├── unity/                     UPM com.fai-link.ork 0.3.5 (Tls) + 0.3.5-debug.1 tarballs
├── csharp/  go/               placeholder roadmaps only — no published bindings yet
│
└── scripts/
    ├── run_all_tests.sh         unified pipeline: Python + C++ (what `make test` runs)
    └── pack_server.sh           repack embed_minimal from a harmonia_ork build tree
```

Everything under `cpp/` is **self-contained**: headers, prebuilt static libraries and
header-only third-party dependencies all ship in the repo, so building the C/C++ demos
never needs the `harmonia_ork` source tree.

---

## Demo Catalog

### Python — [`python/demos/`](python/demos/)

| # | Demo | What it shows | Key flags |
|---|------|---------------|-----------|
| 01 | [`echo`](python/demos/01_echo/) | Minimal full link; dual-channel 25 B `ORKBENCH1` round trip | `--count` |
| 02 | [`reliable_vs_unreliable`](python/demos/02_reliable_vs_unreliable/) | KCP vs raw UDP delivery rate and RTT percentiles on one session | `--iterations` |
| 03 | [`encryption`](python/demos/03_encryption/) | Cipher frame anatomy, seal/open, replay & tamper rejection, encrypted echo | `--rounds` `--offline-only` |
| 04 | [`connection_lifecycle`](python/demos/04_connection_lifecycle/) | State machine: connect → send → idle → disconnect → reconnect | `--idle` `--reconnects` |
| 05 | [`multi_client`](python/demos/05_multi_client/) | N concurrent independent sessions with aggregate success rate | `--clients` `--echoes` |
| 06 | [`latency_measure`](python/demos/06_latency_measure/) | Per-channel RTT min / avg / p50 / p95 / p99 / max | `--pings` `--warmup` |

### C — [`cpp/demos/`](cpp/demos/)

Every demo is pure C11 and includes only the three public C headers.

| # | Demo | Surface | What it shows |
|---|------|---------|---------------|
| 01 | [`echo_server`](cpp/demos/01_echo_server/) | C ABI Host (13 fns) | Minimal server: create → callbacks → start → pump → stop |
| 02 | [`echo_client`](cpp/demos/02_echo_client/) | C ABI Client (9 fns) | Minimal client: 96 B v2 config, caller-driven `pump_once`, dual-channel check |
| 05 | [`broadcast`](cpp/demos/05_broadcast/) | `ork_host_broadcast` + `ork_host_send` | Fan-out: broadcast to all + host-maintained connection table for per-id sends, N×2 matrix |
| 06 | [`encryption`](cpp/demos/06_encryption/) | `ork_host_*` + `ork_client_*` | A/B two-round proof that `encryption_active` follows the server switch |
| 07 | [`tutorial`](cpp/demos/07_tutorial/) | C ABI callbacks | Real host+client walkthrough: on_connected → app command → on_disconnected |

Demos 05, 06 and 07 are **single-process self-proving**: they run host and client in the
same process on an ephemeral port, so they need no external server and exit with a verdict.

### C# (Unity)

The Unity C# runtime source lives in the Ork main repo as
`harmonia_ork/unity/com.fai-link.ork/` (UPM `com.fai-link.ork` **0.3.5**, C ABI 3).
This repository mirrors the packaged tarballs under [`unity/`](unity/):
`0.3.5` formal (`Tls`) and `0.3.5-debug.1` (`PlaintextDev`).

---

## Running Tests

Everything at once:

```bash
make test                     # or directly: bash scripts/run_all_tests.sh
```

The runner reports `[PASS]` / `[FAIL]` / `[SKIP]` per language and exits non-zero if
anything failed. It skips a language cleanly when its toolchain or venv is missing
(`make setup` first for Python).

Per language:

```bash
make test-python              # pytest, 56 tests (offline + online; auto start/stop server)
make test-cpp                 # cmake configure + build + ctest, 3 suites / 136 checks
```

Or directly:

```bash
cd python && .venv/bin/python -m pytest tests/ -v
cd python && .venv/bin/python -m pytest tests/test_frame_codec.py tests/test_cipher.py -v   # offline only
cd cpp && cmake -B build -DCMAKE_BUILD_TYPE=Debug && cmake --build build -j4 && (cd build && ctest --output-on-failure)
```

| Suite | Count | Needs server? |
|-------|-------|---------------|
| Python `pytest` | **56 tests** | No — `conftest.py` starts/stops `server/` automatically (reuses it if already listening; override with `ORK_TEST_PORT`) |
| C++ `ctest` | **3 suites / 136 checks** | No — fully self-contained, ephemeral OS-assigned ports, safe under `ctest -j8` |

---

## Building From Source

The demo server and the `cpp/lib/` delivery payload (`libork_static.a` / `ork_static.lib` + `manifest.json`) are
**built artifacts** produced from the Ork engine repository. To rebuild them:

```bash
# 1. build the minimal embedded host in the engine repo
cmake --build /path/to/harmonia_ork/build-demo --target embed_minimal

# 2. repack it here: bundle dylibs, rewrite install names to @executable_path, ad-hoc re-sign
ORK_ROOT=/path/to/harmonia_ork make pack-server

# 3. verify the binary is genuinely self-contained (only system dylibs should remain)
otool -L server/macos-arm64/bin/embed_minimal
```

`scripts/pack_server.sh` needs `ORK_ROOT` (it fails fast with a usage hint when unset);
it copies every non-system dylib into `server/macos-arm64/lib/`,
rewrites install names to `@executable_path/../lib` (binary) and `@loader_path` (sibling
dylibs), then applies an ad-hoc `codesign` — mandatory on arm64 after `install_name_tool`.

The engine itself (transport core + C ABI + Unity bindings) lives in the separate
**`harmonia_ork`** repository. This repository consumes only its formal delivery package:
the merged static archive plus the three C headers. See
[`server/README.md`](server/README.md) for the packaging story and
[`cpp/README.md`](cpp/README.md) for the link-closure details.

---

## Good To Know

These three bites account for most first-run confusion:

1. **TCP and UDP share one port.** There is no separate UDP port. `embed_minimal` takes a
   single `--gamePort` (default `9400`) and binds both the TCP bootstrap listener and the
   UDP/KCP data socket to it. Change it with `GAME_PORT=9500 bash server/start.sh`.

2. **Client `udp_port` must be set explicitly.** Leaving it `0` falls back to **9401**, which
   nothing listens on — the connect will simply fail. Always set `udp_port = tcp_port`.

3. **The demo server only echoes one exact frame shape.** Its `TransportDemoHandler` echoes
   back, on the same channel, only payloads that are **exactly 25 bytes prefixed with
   `ORKBENCH1`**; anything else is parsed as protobuf and dropped on failure.

   ```
   ORKBENCH1 frame = b"ORKBENCH1" (9 B) + seq (8 B LE) + send_time_ns (8 B LE) = 25 B
   ```

   Every echo demo and test in this repo goes through that single path.

Also worth reading before you integrate:

- **`ork_host_pump_once()` does not drive the network loop.** It is a ~1 ms cooperative yield;
  the host's IO is driven by an internal pump thread. Real caller-driven pumping exists only
  on the client side (`ork_client_pump_once()` → `io.poll()` + `io.restart()`), which a Unity
  or single-threaded client must call every frame.
- **Callbacks fire on Ork's internal strand thread.** Keep them non-blocking and never call
  `stop()` / `destroy()` from inside one (deadlock). `disconnect()` is safe.
- **C ABI Host bootstrap is v2 and defaults to TLS.** `OrkHostConfig` (96 B) carries
  `bootstrap_security_mode` / `tls_cert_file` / `tls_key_file`; leaving the mode at 0 means
  TLS 1.3, and a missing certificate/key fails closed. The demo picks the mode from the
  payload's `manifest.json` (or `ORK_BOOTSTRAP=tls|plaintext`), with Host and Client using
  the   same source. `cpp/lib/<triplet>/` now holds the **0.2.5 / ABI 3 formal and debug payloads**
  (TLS ON, plaintext OFF); plaintext loopback demos require a separately built dev-only
  package (`--allow-plaintext-bootstrap` / `-AllowPlaintextBootstrap`).
- **ABI v3 adds `OrkDisconnect_ConnectFailed = 8`** (distinguishes initial connect
  failure from disconnect after connect) and widens `OrkStats.disconnects_by_reason`
  to 9 slots; enum values 0–7 are unchanged.
- Full caveats and the log-routing table:
  [`cpp/README.md`](cpp/README.md) → *Known Limitations*.

---

## Security Note

The demo server is configured with `bootstrap_security: plaintext_dev` and compiled with
`-DORK_ALLOW_PLAINTEXT_BOOTSTRAP=ON`. The TCP bootstrap listener is **hard-bound to
loopback**, so remote clients cannot reach it. The data-channel cipher
(ChaCha20-Poly1305 AEAD) **remains active regardless** — bootstrap security and payload
encryption are independent.

This configuration is for local demos only. Production must use `bootstrap_security: tls`
with a real certificate chain and private key, and a binary built with the default
`-DORK_ALLOW_PLAINTEXT_BOOTSTRAP=OFF`, which physically removes the plaintext path.
See [`server/README.md`](server/README.md).

---

## Makefile Targets

```bash
make help           # list all targets
make setup          # Python venv + deps + KCP bridge + offline self-check
make pack-server    # repack embed_minimal from a harmonia_ork build (needs ORK_ROOT)
make server-start   # start the demo server in the background
make server-stop    # graceful stop (SIGTERM, then SIGKILL after 5 s)
make test           # Python + C++ via scripts/run_all_tests.sh (pass/fail/skip summary)
make test-python    # Python tests only
make test-cpp       # C++ tests only
make demo-echo      # start server → run Python echo demo → stop server
make clean          # remove venv, build dirs, server runtime files
```

---

## License

MIT — see [`LICENSE`](LICENSE).
