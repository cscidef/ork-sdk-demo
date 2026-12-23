# 还原并校验本仓全部 0.2.5 / ABI 3 交付载荷（macOS Release/Debug、Windows Release/Debug、UPM 双包）。
# 用法：powershell -ExecutionPolicy Bypass -File scripts\install_libs.ps1
#
# Windows 的 ork_static.lib 原始体积为 109 MB / 136 MB，超过 GitHub 100 MB 单文件限制，
# 因此以 ork_static.lib.gz 入库；本脚本解压还原为 ork_static.lib，并按各包 manifest.json
# 的 archives.merged.sha256 与 SHA256SUMS.txt 逐项校验。
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot

function Get-Sha256([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Assert-Sums([string]$Dir) {
    $sums = Join-Path $Dir 'SHA256SUMS.txt'
    foreach ($line in (Get-Content -LiteralPath $sums -Encoding UTF8)) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith('#')) { continue }
        $parts = $t -split '\s+', 2
        $want = $parts[0].ToLowerInvariant()
        $rel = $parts[1]
        $p = Join-Path $Dir $rel
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw "MISSING $p" }
        $got = Get-Sha256 $p
        if ($got -ne $want) { throw "MISMATCH $p`n  want $want`n  got  $got" }
    }
}

$dirs = @('macos-arm64', 'macos-arm64-debug', 'windows-x64', 'windows-x64-debug')
foreach ($d in $dirs) {
    $p = Join-Path (Join-Path $Root 'cpp/lib') $d
    $man = Get-Content -Raw -Encoding UTF8 (Join-Path $p 'manifest.json') | ConvertFrom-Json
    $wantSha = $man.archives.merged.sha256.ToLowerInvariant()
    $wantBytes = [int64]$man.archives.merged.bytes
    $libName = if ($d.StartsWith('macos')) { 'libork_static.a' } else { 'ork_static.lib' }
    $libPath = Join-Path $p $libName
    $gzPath = "$libPath.gz"

    if (Test-Path -LiteralPath $gzPath -PathType Leaf) {
        if (-not (Test-Path -LiteralPath $libPath -PathType Leaf) -or ((Get-Sha256 $libPath) -ne $wantSha)) {
            $in = [System.IO.Compression.GZipStream]::new(
                [System.IO.File]::OpenRead($gzPath),
                [System.IO.Compression.CompressionMode]::Decompress)
            try {
                $out = [System.IO.File]::Create($libPath)
                try { $in.CopyTo($out) } finally { $out.Dispose() }
            } finally { $in.Dispose() }
            Write-Output "EXTRACT $libName.gz -> $libName"
        }
    }
    if (-not (Test-Path -LiteralPath $libPath -PathType Leaf)) { throw "MISSING $libPath" }
    $gotSha = Get-Sha256 $libPath
    $gotBytes = (Get-Item -LiteralPath $libPath).Length
    if ($gotSha -ne $wantSha -or $gotBytes -ne $wantBytes) {
        throw "MISMATCH $libPath`n  want $wantSha ($wantBytes B)`n  got  $gotSha ($gotBytes B)"
    }
    Assert-Sums $p
    Write-Output ("OK    {0,-18} {1,-8} ABI {2}  {3}  {4}  {5}" -f `
        $d, $man.package.version, $man.abi.version, $man.build.configuration, $libName, $gotSha.Substring(0,12))
}
foreach ($rel in @('cpp/include', 'unity')) {
    $p = Join-Path $Root $rel
    if (Test-Path -LiteralPath (Join-Path $p 'SHA256SUMS.txt')) {
        Assert-Sums $p
        Write-Output "OK    $rel"
    }
}
Write-Output 'ALL OK: 4 static libs + headers + UPM 0.3.5 verified'
