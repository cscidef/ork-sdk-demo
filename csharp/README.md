# Ork SDK - C# Bindings

## Status: Planned (Unity bindings exist in main repo)

Standalone C# bindings (outside Unity) are not yet implemented.
However, a complete Unity C# runtime already exists in the Ork main repository at
`harmonia_ork/unity/com.fai-link.ork/`, and its packaged tarballs are mirrored in this
repository under [`unity/`](../unity/).

## Existing Unity Bindings

The Ork project includes a full Unity UPM package (`com.fai-link.ork` **0.3.5**, C ABI 3;
debug variant `0.3.5-debug.1` with `PlaintextDev`) with:
- `OrkSession.cs` — Host (server) wrapper
- `OrkClientSession.cs` — Client wrapper  
- `OrkNative.cs` / `OrkClientNative.cs` — Raw P/Invoke declarations
- `OrkMainThreadDispatcher.cs` — Unity main-thread event bridge
- `OrkPumpDriver.cs` — Frame-driven pump

These use P/Invoke against the native static/dynamic payload (macOS arm64 delivered;
Windows x64 static payload delivered under `cpp/lib/windows-x64*/`, UPM Windows native
plugin TLS 化仍在交付收口中).

## Planned Approach: .NET P/Invoke

For non-Unity C# (.NET 6+), the same P/Invoke pattern applies:

### Expected API Design

```csharp
namespace Ork.Sdk;

public class OrkHost : IDisposable
{
    public static OrkHost Create(HostConfig config);
    public void Start();
    public void Stop();
    public SendResult Send(uint connectionId, ReadOnlySpan<byte> data, Channel channel);
    public event Action<uint> OnConnected;
    public event Action<uint, DisconnectReason> OnDisconnected;
    public event Action<uint, ReadOnlySpan<byte>, Channel> OnPayload;
}

public class OrkClient : IDisposable
{
    public static OrkClient Create(ClientConfig config);
    public void Connect();
    public void Disconnect();
    public void PumpOnce();
    public SendResult Send(ReadOnlySpan<byte> data, Channel channel);
    public ClientState State { get; }
}
```

### Prerequisites

- .NET 6+ SDK
- Ork native library for your platform:
  - macOS arm64: `ork.bundle` (included in `server/macos-arm64/bundle/`)
  - Windows x64: `ork.dll` (planned)
  - Linux x64: `libork.so` (planned)

### Using the Unity Bindings Directly

If you're building a Unity project, install the UPM package from the Ork main repository:
```json
{
  "dependencies": {
    "com.fai-link.ork": "file:../../harmonia_ork/unity/com.fai-link.ork"
  }
}
```

### Contributing

The C ABI headers are in `cpp/include/ork/sdk/c/`. The Unity C# source in the main repo
(`harmonia_ork/unity/com.fai-link.ork/Runtime/`) serves as the reference implementation for P/Invoke patterns.
